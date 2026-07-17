'use strict';

const { Router } = require('express');
const crypto = require('crypto');
const { z } = require('zod');

const prisma = require('../prisma');
const { HttpError } = require('../errors');
const { requireAuth, requireRole } = require('../middleware/auth');
const { generateSignedToken } = require('../utils/tokens');
const { publishOrder } = require('../utils/realtime');

// Lazy import for crypto (used by tracker code generator).

const router = Router();

// Dispatcher: issue a one-time delivery-confirmation QR for an out_for_delivery
// order (so the customer can scan it on receipt to mark `delivered`).
router.post('/orders/:id/delivery-qr', requireAuth, requireRole('dispatcher'), async (req, res, next) => {
  try {
    const order = await prisma.order.findUnique({ where: { id: req.params.id } });
    if (!order) throw new HttpError(404, 'order_not_found', 'No such order.');
    if (order.dispatcherId !== req.auth.sub) {
      throw new HttpError(403, 'not_your_order', 'Not your order.');
    }
    if (order.status !== 'out_for_delivery') {
      throw new HttpError(409, 'invalid_status', `Cannot issue delivery QR for status ${order.status}.`);
    }
    const token = generateSignedToken();
    // 5-minute window per the locked-in spec.
    const qr = await prisma.qrToken.create({
      data: {
        orderId: order.id,
        purpose: 'delivery',
        token,
        expiresAt: new Date(Date.now() + 5 * 60 * 1000),
      },
    });
    return res.json({
      qrToken: qr.token,
      expiresAt: qr.expiresAt,
    });
  } catch (err) {
    return next(err);
  }
});

module.exports = router;