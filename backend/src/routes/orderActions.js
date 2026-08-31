'use strict';

const { Router } = require('express');

const prisma = require('../prisma');
const { HttpError } = require('../errors');
const { requireAuth } = require('../middleware/auth');
const { publishOrder } = require('../utils/realtime');

const router = Router();

function orderShape(row, items = [], events = []) {
  return {
    id: row.id,
    orderType: row.orderType,
    status: row.status,
    customerId: row.customerId,
    restaurantId: row.restaurantId,
    tableId: row.tableId,
    tableLabel: row.table?.label ?? null,
    waiterId: row.waiterId,
    waiterName: row.waiter?.fullName ?? null,
    deliveryAddress: row.deliveryAddress,
    dispatcherId: row.dispatcherId,
    dispatcherName: row.dispatcher?.fullName ?? null,
    distanceKm: row.distanceKm === null || row.distanceKm === undefined ? null : Number(row.distanceKm),
    dispatchFee: row.dispatchFee === null || row.dispatchFee === undefined ? null : Number(row.dispatchFee),
    subtotal: Number(row.subtotal),
    total: Number(row.total),
    paystackReference: row.paystackReference,
    receiptToken: row.receiptToken,
    trackerCode: row.trackerCode,
    placedAt: row.placedAt,
    updatedAt: row.updatedAt,
    items: items.map((it) => ({
      id: it.id,
      orderId: it.orderId,
      menuItemId: it.menuItemId,
      name: it.name,
      quantity: it.quantity,
      unitPrice: Number(it.unitPrice),
      lineTotal: Number(it.lineTotal),
    })),
    statusHistory: events.map((e) => ({
      fromStatus: e.fromStatus,
      toStatus: e.toStatus,
      actorRole: e.actorRole,
      createdAt: e.createdAt,
    })),
  };
}

// Customer: my orders, newest first.
router.get('/mine', requireAuth, async (req, res, next) => {
  try {
    const orders = await prisma.order.findMany({
      where: { customerId: req.auth.sub },
      include: { items: true, table: true, waiter: true, dispatcher: true },
      orderBy: { placedAt: 'desc' },
      take: 50,
    });
    return res.json({ orders: orders.map((o) => orderShape(o, o.items)) });
  } catch (err) {
    return next(err);
  }
});

const ALLOWED_READ_ROLES = new Set(['customer', 'admin', 'dispatcher', 'waiter']);

router.get('/:id', requireAuth, async (req, res, next) => {
  try {
    const id = req.params.id;
    const order = await prisma.order.findUnique({
      where: { id },
      include: {
        items: true,
        table: true,
        waiter: true,
        dispatcher: true,
      },
    });
    if (!order) throw new HttpError(404, 'order_not_found', 'No such order.');

    // Role-based access.
    const role = req.auth.role;
    if (role === 'customer' && order.customerId !== req.auth.sub) {
      throw new HttpError(403, 'not_your_order', 'Not your order.');
    }
    if (role === 'waiter' && order.waiterId !== req.auth.sub) {
      throw new HttpError(403, 'not_your_order', 'Not your order.');
    }
    if (role === 'dispatcher' && order.dispatcherId !== req.auth.sub) {
      throw new HttpError(403, 'not_your_order', 'Not your order.');
    }
    if (!ALLOWED_READ_ROLES.has(role)) {
      throw new HttpError(403, 'forbidden', 'Cannot view this order.');
    }

    const events = await prisma.orderStatusEvent.findMany({
      where: { orderId: id },
      orderBy: { createdAt: 'asc' },
    });
    return res.json({ order: orderShape(order, order.items, events) });
  } catch (err) {
    return next(err);
  }
});

// Customer cancels an order. Allowed only from placed or payment_confirmed.
router.post('/:id/cancel', requireAuth, async (req, res, next) => {
  try {
    const order = await prisma.order.findUnique({ where: { id: req.params.id } });
    if (!order) throw new HttpError(404, 'order_not_found', 'No such order.');
    if (order.customerId !== req.auth.sub) {
      throw new HttpError(403, 'not_your_order', 'Not your order.');
    }
    if (!['placed', 'payment_confirmed'].includes(order.status)) {
      throw new HttpError(409, 'cannot_cancel', `Cannot cancel order in status ${order.status}.`);
    }
    const updated = await prisma.$transaction(async (tx) => {
      const o = await tx.order.update({
        where: { id: order.id },
        data: { status: 'cancelled' },
      });
      await tx.orderStatusEvent.create({
        data: {
          orderId: order.id,
          fromStatus: order.status,
          toStatus: 'cancelled',
          actorUserId: req.auth.sub,
          actorRole: 'customer',
        },
      });
      return o;
    });
    publishOrder(order.id);
    return res.json({ order: orderShape(updated) });
  } catch (err) {
    return next(err);
  }
});

// Customer or Admin: email receipt with scannable QR code
const emailReceiptSchema = require('zod').z.object({
  email: require('zod').z.string().email().optional(),
});

router.post('/:id/email-receipt', requireAuth, async (req, res, next) => {
  try {
    const id = req.params.id;
    const body = emailReceiptSchema.parse(req.body || {});
    const order = await prisma.order.findUnique({
      where: { id },
      include: { items: true, table: true, customer: true, restaurant: true },
    });
    if (!order) throw new HttpError(404, 'order_not_found', 'No such order.');

    // Only customer who owns the order or admin can request receipt email
    if (req.auth.role === 'customer' && order.customerId !== req.auth.sub) {
      throw new HttpError(403, 'not_your_order', 'Not your order.');
    }

    const targetEmail = body.email || order.customer?.email || req.auth.email;
    if (!targetEmail) {
      throw new HttpError(400, 'missing_email', 'No recipient email address available.');
    }

    const { orderReceiptQrEmail, sendEmail } = require('../services/email');
    const emailData = await orderReceiptQrEmail({
      order,
      customerName: order.customer?.fullName,
      restaurantName: order.restaurant?.name || 'Melodian Restaurant',
    });

    const result = await sendEmail({
      to: targetEmail,
      ...emailData,
    });

    return res.json({
      ok: true,
      delivered: result.delivered,
      recipient: targetEmail,
      messageId: result.messageId,
    });
  } catch (err) {
    return next(err);
  }
});

module.exports = router;