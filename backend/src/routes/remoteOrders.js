'use strict';

const { Router } = require('express');
const { z } = require('zod');

const prisma = require('../prisma');
const { HttpError } = require('../errors');
const { requireAuth, requireRole } = require('../middleware/auth');
const { publishOrder } = require('../utils/realtime');

const router = Router();

function generateTrackerCode() {
  const alphabet = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
  const bytes = require('crypto').randomBytes(4);
  let out = 'MLD-';
  for (const b of bytes) out += alphabet[b % alphabet.length];
  return out;
}

const placeRemoteSchema = z.object({
  dispatcherId: z.string().uuid(),
  deliveryAddress: z.string().min(5).max(500),
  distanceKm: z.number().nonnegative().max(500).default(0),
  items: z.array(z.object({
    menuItemId: z.string().uuid(),
    quantity: z.number().int().positive(),
  })).min(1).max(50),
  notes: z.string().max(500).optional(),
});

router.post('/remote', requireAuth, async (req, res, next) => {
  try {
    const body = placeRemoteSchema.parse(req.body);

    const [dispatcher, restaurant] = await Promise.all([
      prisma.user.findUnique({ where: { id: body.dispatcherId } }),
      prisma.restaurant.findFirstOrThrow(),
    ]);
    if (!dispatcher || dispatcher.role !== 'dispatcher' || !dispatcher.isActive) {
      throw new HttpError(404, 'dispatcher_not_found', 'That dispatcher is not available.');
    }
    if (dispatcher.dispatcherAvailability !== 'available') {
      throw new HttpError(409, 'dispatcher_busy', 'That dispatcher is currently busy.');
    }

    const order = await prisma.$transaction(async (tx) => {
      const menuItemIds = body.items.map((i) => i.menuItemId);
      const fresh = await tx.menuItem.findMany({ where: { id: { in: menuItemIds } } });
      if (fresh.length !== menuItemIds.length) {
        throw new HttpError(404, 'menu_item_not_found', 'One or more menu items no longer exist.');
      }
      const byId = new Map(fresh.map((m) => [m.id, m]));

      // Stock check + atomic decrement.
      for (const line of body.items) {
        const item = byId.get(line.menuItemId);
        if (!item.available) {
          throw new HttpError(409, 'menu_item_unavailable', `${item.name} is unavailable.`);
        }
        if (item.stock < line.quantity) {
          throw new HttpError(409, 'out_of_stock', `${item.name} only has ${item.stock} left.`);
        }
      }

      const lines = [];
      let subtotal = 0;
      for (const line of body.items) {
        const item = byId.get(line.menuItemId);
        const decremented = await tx.menuItem.updateMany({
          where: { id: item.id, stock: { gte: line.quantity } },
          data: { stock: { decrement: line.quantity } },
        });
        if (decremented.count !== 1) {
          const freshAgain = await tx.menuItem.findUnique({ where: { id: item.id } });
          throw new HttpError(
            409,
            'out_of_stock',
            `${item.name} has only ${freshAgain?.stock ?? 0} left.`,
          );
        }
        const lineTotal = Number(item.price) * line.quantity;
        subtotal += lineTotal;
        lines.push({
          menuItemId: item.id,
          name: item.name,
          quantity: line.quantity,
          unitPrice: Number(item.price),
          lineTotal,
        });
      }

      // Dispatch fee from dispatcher's rate card.
      const dispatchFee = Number(dispatcher.baseRate ?? 0) +
          Number(dispatcher.perKmRate ?? 0) * body.distanceKm;

      const o = await tx.order.create({
        data: {
          orderType: 'remote',
          status: 'placed',
          customerId: req.auth.sub,
          restaurantId: restaurant.id,
          dispatcherId: dispatcher.id,
          deliveryAddress: body.deliveryAddress,
          distanceKm: body.distanceKm,
          dispatchFee,
          subtotal,
          total: subtotal + dispatchFee,
          trackerCode: generateTrackerCode(),
          notes: body.notes,
          items: { create: lines.map((l) => ({
            menuItemId: l.menuItemId,
            name: l.name,
            quantity: l.quantity,
            unitPrice: l.unitPrice,
            lineTotal: l.lineTotal,
          })) },
        },
        include: { items: true },
      });
      await tx.orderStatusEvent.create({
        data: {
          orderId: o.id,
          fromStatus: null,
          toStatus: 'placed',
          actorUserId: req.auth.sub,
          actorRole: 'customer',
        },
      });
      return o;
    });

    return res.status(201).json({
      order: {
        id: order.id,
        orderType: order.orderType,
        status: order.status,
        customerId: order.customerId,
        restaurantId: order.restaurantId,
        dispatcherId: order.dispatcherId,
        deliveryAddress: order.deliveryAddress,
        distanceKm: Number(order.distanceKm),
        dispatchFee: Number(order.dispatchFee),
        subtotal: Number(order.subtotal),
        total: Number(order.total),
        trackerCode: order.trackerCode,
        placedAt: order.placedAt,
        items: order.items.map((it) => ({
          id: it.id, orderId: it.orderId, menuItemId: it.menuItemId,
          name: it.name, quantity: it.quantity,
          unitPrice: Number(it.unitPrice), lineTotal: Number(it.lineTotal),
        })),
      },
    });
  } catch (err) {
    return next(err);
  }
});

// Dispatcher status transitions for remote orders. Reuses the same
// transition rules as in-restaurant but updates the remote flow.
const transitionSchema = z.object({
  status: z.enum(['preparing', 'dispatched', 'out_for_delivery', 'delivered', 'completed']),
});

router.post('/:id/status', requireAuth, requireRole('dispatcher', 'admin'), async (req, res, next) => {
  try {
    const { status } = transitionSchema.parse(req.body);
    const order = await prisma.order.findUnique({ where: { id: req.params.id } });
    if (!order) throw new HttpError(404, 'order_not_found', 'No such order.');

    const allowed = {
      placed: ['payment_confirmed', 'cancelled'],
      payment_confirmed: ['preparing', 'cancelled'],
      preparing: ['dispatched'],
      dispatched: ['out_for_delivery'],
      out_for_delivery: ['delivered'],
      delivered: ['completed'],
      completed: [],
      cancelled: [],
      ready: [],
      served: [],
    };
    if (!(allowed[order.status] || []).includes(status)) {
      throw new HttpError(409, 'invalid_transition', `Cannot move ${order.status} → ${status}.`);
    }
    if (req.auth.role === 'dispatcher' && order.dispatcherId !== req.auth.sub) {
      throw new HttpError(403, 'not_your_order', 'Not your order.');
    }

    const updated = await prisma.$transaction(async (tx) => {
      const o = await tx.order.update({
        where: { id: order.id },
        data: {
          status,
          ...(status === 'delivered' ? { completedAt: new Date() } : {}),
        },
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
      // Auto-free the dispatcher on delivery.
      if (status === 'delivered' && order.dispatcherId) {
        await tx.user.update({
          where: { id: order.dispatcherId },
          data: { totalDeliveries: { increment: 1 }, dispatcherAvailability: 'available' },
        });
      }
      return o;
    });
    publishOrder(order.id);
    const fresh = await prisma.order.findUnique({
      where: { id: order.id },
      include: { items: true },
    });
    return res.json({
      order: {
        id: fresh.id,
        orderType: fresh.orderType,
        status: fresh.status,
        customerId: fresh.customerId,
        restaurantId: fresh.restaurantId,
        dispatcherId: fresh.dispatcherId,
        deliveryAddress: fresh.deliveryAddress,
        distanceKm: fresh.distanceKm === null ? null : Number(fresh.distanceKm),
        dispatchFee: fresh.dispatchFee === null ? null : Number(fresh.dispatchFee),
        subtotal: Number(fresh.subtotal),
        total: Number(fresh.total),
        trackerCode: fresh.trackerCode,
        placedAt: fresh.placedAt,
        items: fresh.items.map((it) => ({
          id: it.id, orderId: it.orderId, menuItemId: it.menuItemId,
          name: it.name, quantity: it.quantity,
          unitPrice: Number(it.unitPrice), lineTotal: Number(it.lineTotal),
        })),
      },
    });
  } catch (err) {
    return next(err);
  }
});

module.exports = router;