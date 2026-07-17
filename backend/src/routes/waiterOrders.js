'use strict';

const { Router } = require('express');
const { z } = require('zod');

const prisma = require('../prisma');
const { HttpError } = require('../errors');
const { requireAuth, requireRole } = require('../middleware/auth');
const { publishOrder } = require('../utils/realtime');

const router = Router();

const ALLOWED_IN_RESTAURANT = {
  placed: ['payment_confirmed', 'cancelled'],
  payment_confirmed: ['preparing', 'cancelled'],
  preparing: ['ready'],
  ready: ['served'],
  served: ['completed'],
  delivered: ['completed'],
  completed: [],
  cancelled: [],
  dispatched: [],
  out_for_delivery: [],
};

function validateTransition(orderType, fromStatus, toStatus) {
  const allowed = ALLOWED_IN_RESTAURANT[fromStatus] || [];
  // For now we only encode the in_restaurant flow in the route; remote is
  // Step 5. The remote transitions will use the same table with extended keys.
  return allowed.includes(toStatus);
}

function orderFromRow(row, items = []) {
  return {
    id: row.id,
    orderType: row.orderType,
    status: row.status,
    customerId: row.customerId,
    restaurantId: row.restaurantId,
    tableId: row.tableId,
    waiterId: row.waiterId,
    subtotal: Number(row.subtotal),
    total: Number(row.total),
    paystackReference: row.paystackReference,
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
  };
}

router.get('/', requireAuth, requireRole('waiter'), async (req, res, next) => {
  try {
    const orders = await prisma.order.findMany({
      where: {
        waiterId: req.auth.sub,
        orderType: 'in_restaurant',
        status: { in: ['placed', 'payment_confirmed', 'preparing', 'ready', 'served'] },
      },
      include: { items: true, table: true },
      orderBy: { placedAt: 'asc' },
    });
    return res.json({
      orders: orders.map((o) => ({
        ...orderFromRow(o, o.items),
        tableLabel: o.table?.label ?? null,
      })),
    });
  } catch (err) {
    return next(err);
  }
});

const statusSchema = z.object({
  status: z.enum(['payment_confirmed', 'preparing', 'ready', 'served', 'completed']),
});

router.post('/:id/status', requireAuth, requireRole('waiter', 'admin'), async (req, res, next) => {
  try {
    const { status } = statusSchema.parse(req.body);
    const order = await prisma.order.findUnique({ where: { id: req.params.id } });
    if (!order) throw new HttpError(404, 'order_not_found', 'No such order.');
    if (!validateTransition(order.orderType, order.status, status)) {
      throw new HttpError(409, 'invalid_transition', `Cannot move ${order.status} → ${status}.`);
    }
    if (req.auth.role === 'waiter' && order.waiterId !== req.auth.sub) {
      throw new HttpError(403, 'not_your_order', 'This order is not assigned to you.');
    }
    const updated = await prisma.$transaction(async (tx) => {
      const o = await tx.order.update({
        where: { id: order.id },
        data: { status, ...(status === 'completed' ? { completedAt: new Date() } : {}) },
        include: { items: true },
      });
      await tx.orderStatusEvent.create({
        data: {
          orderId: order.id,
          fromStatus: order.status,
          toStatus: status,
          actorUserId: req.auth.sub,
          actorRole: req.auth.role,
        },
      });
      // Free the waiter once the order is complete.
      if (status === 'served' && order.waiterId) {
        await tx.user.update({
          where: { id: order.waiterId },
          data: { waiterStatus: 'free' },
        });
      }
      return o;
    });
    publishOrder(order.id);
    return res.json({ order: orderFromRow(updated, updated.items) });
  } catch (err) {
    return next(err);
  }
});

module.exports = router;