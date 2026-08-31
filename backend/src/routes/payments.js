'use strict';

const { Router } = require('express');
const crypto = require('crypto');
const { z } = require('zod');

const prisma = require('../prisma');
const { HttpError } = require('../errors');
const { requireAuth } = require('../middleware/auth');
const { initializeTransaction, verifyTransaction } = require('../services/paystack');
const { generateSignedToken } = require('../utils/tokens');
const { generateReceiptToken } = require('../receipts');
const { publishOrder } = require('../utils/realtime');

const router = Router();

const initializeSchema = z.object({
  orderId: z.string().uuid(),
  callbackUrl: z.string().url().optional(),
});

/**
 * Step 1 of the Paystack flow (locked-in spec §3). Calls Paystack to create a
 * transaction for this order, returns the `authorization_url` for the app
 * to open in the browser (or a mock URL in dev).
 *
 * The `reference` is stored on the order as `paystack_reference` so we can
 * re-verify later.
 */
router.post('/initialize', requireAuth, async (req, res, next) => {
  try {
    const body = initializeSchema.parse(req.body);
    const order = await prisma.order.findUnique({ where: { id: body.orderId } });
    if (!order || order.customerId !== req.auth.sub) {
      throw new HttpError(404, 'order_not_found', 'No such order.');
    }
    if (order.status !== 'placed') {
      throw new HttpError(409, 'invalid_status', `Cannot pay for order in status ${order.status}.`);
    }

    const reference = `mlodian-${order.id}-${Date.now()}`;
    const init = await initializeTransaction({
      email: req.auth.email || `${req.auth.sub}@melodian.local`,
      amountKobo: Math.round(Number(order.total) * 100), // NGN × 100 = kobo
      currency: 'NGN',
      reference,
      callbackUrl: body.callbackUrl,
    });

    await prisma.order.update({
      where: { id: order.id },
      data: { paystackReference: init.reference },
    });

    return res.json({
      reference: init.reference,
      authorizationUrl: init.authorization_url,
      isMock: init.isMock,
    });
  } catch (err) {
    return next(err);
  }
});

const verifySchema = z.object({
  orderId: z.string().uuid(),
  reference: z.string().min(1),
});

/**
 * Step 2 of the Paystack flow. Server-verifies with Paystack — only moves the
 * order to `payment_confirmed` if Paystack confirms `status === 'success'`.
 * Issues a one-time payment-confirmation QR that the customer then shows to
 * the waiter (consumed by `/api/qr/consume`).
 */
router.post('/verify', requireAuth, async (req, res, next) => {
  let orderId = null;
  try {
    const body = verifySchema.parse(req.body);
    const order = await prisma.order.findUnique({ where: { id: body.orderId } });
    if (!order || order.customerId !== req.auth.sub) {
      throw new HttpError(404, 'order_not_found', 'No such order.');
    }
    orderId = order.id;
    if (order.status === 'payment_confirmed') {
      // Idempotent: re-verifying a paid order returns the existing payment QR.
      const existingQr = await prisma.qrToken.findFirst({
        where: { orderId: order.id, purpose: 'payment', used: false },
      });
      return res.json({ order, paymentQrToken: existingQr?.token ?? null });
    }
    if (order.status !== 'placed') {
      throw new HttpError(409, 'invalid_status', `Cannot verify order in status ${order.status}.`);
    }

    const result = await verifyTransaction(body.reference);
    if (result.status !== 'success') {
      throw new HttpError(402, 'payment_failed', `Paystack reports status=${result.status}.`);
    }

    const updated = await prisma.$transaction(async (tx) => {
      const receiptToken = generateReceiptToken({
        orderId: order.id,
        totalKobo: Math.round(Number(order.total) * 100),
        currency: 'NGN',
        issuedAt: new Date().toISOString(),
      });
      const o = await tx.order.update({
        where: { id: order.id },
        data: {
          status: 'payment_confirmed',
          paystackReference: result.reference,
          receiptToken,
        },
      });
      await tx.orderStatusEvent.create({
        data: {
          orderId: order.id,
          fromStatus: 'placed',
          toStatus: 'payment_confirmed',
          actorUserId: req.auth.sub,
          actorRole: 'customer',
        },
      });
      // Issue the one-time payment confirmation QR.
      const qr = await tx.qrToken.create({
        data: {
          orderId: order.id,
          purpose: 'payment',
          token: generateSignedToken(),
          expiresAt: new Date(Date.now() + 24 * 60 * 60 * 1000), // 24h
        },
      });
      return { order: o, paymentQrToken: qr.token };
    });

    // Best-effort background receipt email dispatch with embedded QR code.
    (async () => {
      try {
        const fullOrder = await prisma.order.findUnique({
          where: { id: order.id },
          include: { items: true, table: true, customer: true, restaurant: true },
        });
        if (fullOrder && fullOrder.customer?.email) {
          const { orderReceiptQrEmail, sendEmail } = require('../services/email');
          const emailData = await orderReceiptQrEmail({
            order: fullOrder,
            customerName: fullOrder.customer.fullName,
            restaurantName: fullOrder.restaurant?.name || 'Melodian Restaurant',
          });
          await sendEmail({
            to: fullOrder.customer.email,
            ...emailData,
          });
        }
      } catch (err) {
        // eslint-disable-next-line no-console
        console.error('[payment-verify] background receipt email failed:', err);
      }
    })();

    return res.json(updated);
  } catch (err) {
    return next(err);
  } finally {
    if (orderId) publishOrder(orderId);
  }
});

const consumeSchema = z.object({
  token: z.string().min(8),
});

/**
 * Atomic QR consume (locked-in spec §2 item 2). Single `UPDATE ... WHERE used = false
 * AND expires_at > now() ... RETURNING` — no SELECT-then-UPDATE gap. Idempotent:
 * a re-scan returns the same result, never errors and never double-applies.
 *
 * Side effects per purpose:
 * - payment: order placed → payment_confirmed (or stays if already past)
 * - dispatch: order payment_confirmed/preparing → dispatched
 * - delivery: order out_for_delivery → delivered
 */
router.post('/consume', requireAuth, async (req, res, next) => {
  try {
    const { token } = consumeSchema.parse(req.body);
    const now = new Date();

    const result = await prisma.$transaction(async (tx) => {
      // Atomic flip.
      const flipped = await tx.qrToken.updateMany({
        where: { token, used: false, expiresAt: { gt: now } },
        data: { used: true, usedAt: now },
      });
      if (flipped.count === 0) {
        // Read to report a specific error.
        const row = await tx.qrToken.findUnique({ where: { token } });
        if (!row) {
          return { ok: false, error: 'token_not_found', httpStatus: 404 };
        }
        if (row.used) {
          return { ok: false, error: 'token_already_used', usedAt: row.usedAt, httpStatus: 409 };
        }
        if (row.expiresAt <= now) {
          return { ok: false, error: 'token_expired', httpStatus: 410 };
        }
        return { ok: false, error: 'token_invalid', httpStatus: 400 };
      }
      const row = await tx.qrToken.findUnique({ where: { token } });
      const order = await tx.order.findUnique({ where: { id: row.orderId } });

      // Side effect per purpose.
      if (row.purpose === 'payment' && order.status === 'placed') {
        await tx.order.update({
          where: { id: order.id },
          data: { status: 'payment_confirmed' },
        });
        await tx.orderStatusEvent.create({
          data: {
            orderId: order.id,
            fromStatus: 'placed',
            toStatus: 'payment_confirmed',
            actorUserId: req.auth.sub,
            actorRole: req.auth.role,
          },
        });
      } else if (row.purpose === 'dispatch' && ['payment_confirmed', 'preparing'].includes(order.status)) {
        await tx.order.update({
          where: { id: order.id },
          data: { status: 'dispatched' },
        });
        await tx.orderStatusEvent.create({
          data: {
            orderId: order.id,
            fromStatus: order.status,
            toStatus: 'dispatched',
            actorUserId: req.auth.sub,
            actorRole: req.auth.role,
          },
        });
      } else if (row.purpose === 'delivery' && order.status === 'out_for_delivery') {
        await tx.order.update({
          where: { id: order.id },
          data: { status: 'delivered', completedAt: now },
        });
        await tx.orderStatusEvent.create({
          data: {
            orderId: order.id,
            fromStatus: 'out_for_delivery',
            toStatus: 'delivered',
            actorUserId: req.auth.sub,
            actorRole: req.auth.role,
          },
        });
      }

      return { ok: true, orderId: row.orderId, purpose: row.purpose };
    });

    if (!result.ok) {
      throw new HttpError(result.httpStatus, result.error, `QR ${result.error.replace(/_/g, ' ')}.`);
    }
    publishOrder(result.orderId);
    return res.json({ ok: true, orderId: result.orderId, purpose: result.purpose });
  } catch (err) {
    return next(err);
  }
});

/**
 * Public tracker (locked-in spec §5 — anyone with the code can read the
 * current status). No auth required.
 */
router.get('/track/:code', async (req, res, next) => {
  try {
    const order = await prisma.order.findUnique({
      where: { trackerCode: req.params.code },
      include: { items: true, table: true },
    });
    if (!order) throw new HttpError(404, 'invalid_code', 'Tracker code not recognised.');
    return res.json({
      order: {
        id: order.id,
        orderType: order.orderType,
        status: order.status,
        placedAt: order.placedAt,
        updatedAt: order.updatedAt,
        tableLabel: order.table?.label ?? null,
        items: order.items.map((i) => ({
          id: i.id,
          name: i.name,
          quantity: i.quantity,
        })),
      },
    });
  } catch (err) {
    return next(err);
  }
});

// Public route: anyone with a receipt token can verify it (used by the
// receipt-PDF's QR scanner in the wild).
const receiptVerifySchema = z.object({ token: z.string().min(8) });
router.post('/receipt/verify', async (req, res, next) => {
  try {
    const { token } = receiptVerifySchema.parse(req.body);
    const { verifyReceiptToken } = require('../receipts');
    const payload = verifyReceiptToken(token);
    if (!payload) throw new HttpError(400, 'invalid_receipt', 'Receipt signature failed.');
    return res.json({ valid: true, payload });
  } catch (err) {
    return next(err);
  }
});

// Same but via GET /api/payments/receipt/:token (convenience for QR scanning
// from outside the app).
router.get('/receipt/:token', async (req, res, next) => {
  try {
    const { verifyReceiptToken } = require('../receipts');
    const payload = verifyReceiptToken(req.params.token);
    if (!payload) throw new HttpError(400, 'invalid_receipt', 'Receipt signature failed.');
    return res.json({ valid: true, payload });
  } catch (err) {
    return next(err);
  }
});

module.exports = router;