'use strict';

const { Router } = require('express');
const { z } = require('zod');
const crypto = require('crypto');

const prisma = require('../prisma');
const { HttpError } = require('../errors');
const { requireAuth } = require('../middleware/auth');
const { publishOrder } = require('../utils/realtime');

const router = Router();

function generateTrackerCode() {
  const alphabet = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
  const bytes = crypto.randomBytes(4);
  let out = 'MLD-';
  for (const b of bytes) out += alphabet[b % alphabet.length];
  return out;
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
    deliveryAddress: row.deliveryAddress,
    dispatcherId: row.dispatcherId,
    distanceKm: row.distanceKm === null || row.distanceKm === undefined ? null : Number(row.distanceKm),
    dispatchFee: row.dispatchFee === null || row.dispatchFee === undefined ? null : Number(row.dispatchFee),
    subtotal: Number(row.subtotal),
    total: Number(row.total),
    paystackReference: row.paystackReference,
    receiptToken: row.receiptToken,
    trackerCode: row.trackerCode,
    placedAt: row.placedAt,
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

const lineSchema = z.object({
  menuItemId: z.string().uuid(),
  quantity: z.number().int().positive(),
});

const placeInRestaurantSchema = z.object({
  tableId: z.string().uuid().optional(),
  waiterId: z.string().uuid(),
  items: z.array(lineSchema).min(1).max(50),
  notes: z.string().max(500).optional(),
});

router.post('/in-restaurant', requireAuth, async (req, res, next) => {
  let createdId = null;
  try {
    const body = placeInRestaurantSchema.parse(req.body);

    // Look up waiter + table in parallel; reject early if either is invalid.
    const [waiter, table] = await Promise.all([
      prisma.user.findUnique({ where: { id: body.waiterId } }),
      body.tableId
        ? prisma.restaurantTable.findUnique({ where: { id: body.tableId } })
        : Promise.resolve(null),
    ]);
    if (!waiter || waiter.role !== 'waiter' || !waiter.isActive) {
      throw new HttpError(404, 'waiter_not_found', 'That waiter is not available.');
    }
    if (waiter.waiterStatus !== 'free') {
      throw new HttpError(409, 'waiter_busy', 'That waiter is currently busy.');
    }
    if (body.tableId && (!table || !table.isActive)) {
      throw new HttpError(404, 'table_not_found', 'That table is not available.');
    }

    // Use $transaction to atomically:
    //   1. Decrement stock (fails if any item has insufficient stock)
    //   2. Insert order + order_items
    //   3. Flip waiter status to 'occupied'
    //   4. Insert the first OrderStatusEvent
    const result = await prisma.$transaction(async (tx) => {
      const menuItemIds = body.items.map((i) => i.menuItemId);
      const fresh = await tx.menuItem.findMany({ where: { id: { in: menuItemIds } } });
      if (fresh.length !== menuItemIds.length) {
        throw new HttpError(404, 'menu_item_not_found', 'One or more menu items no longer exist.');
      }
      const byId = new Map(fresh.map((m) => [m.id, m]));

      // Stock check + decrement: build an immutable snapshot of decrements.
      // We use `update ... where stock >= qty` (atomic in Postgres) so the
      // decrement either succeeds or returns null — no SELECT-then-UPDATE race.
      for (const line of body.items) {
        const item = byId.get(line.menuItemId);
        if (!item.available) {
          throw new HttpError(
            409,
            'menu_item_unavailable',
            `${item.name} is currently unavailable.`,
          );
        }
        if (item.stock < line.quantity) {
          throw new HttpError(
            409,
            'out_of_stock',
            `${item.name} has only ${item.stock} left in stock.`,
          );
        }
      }

      // Apply stock decrements and compose order line items.
      const orderLines = [];
      let subtotal = 0;
      for (const line of body.items) {
        const item = byId.get(line.menuItemId);
        const decremented = await tx.menuItem.updateMany({
          where: { id: item.id, stock: { gte: line.quantity } },
          data: { stock: { decrement: line.quantity } },
        });
        if (decremented.count !== 1) {
          // Re-read for a useful error.
          const freshAgain = await tx.menuItem.findUnique({ where: { id: item.id } });
          throw new HttpError(
            409,
            'out_of_stock',
            `${item.name} has only ${freshAgain?.stock ?? 0} left in stock.`,
          );
        }
        const lineTotal = Number(item.price) * line.quantity;
        subtotal += lineTotal;
        orderLines.push({
          menuItemId: item.id,
          name: item.name,
          quantity: line.quantity,
          unitPrice: Number(item.price),
          lineTotal,
        });
      }

      // OrderStatus first, then items. The status event goes in last.
      const order = await tx.order.create({
        data: {
          orderType: 'in_restaurant',
          status: 'placed',
          customerId: req.auth.sub,
          restaurantId: table?.restaurantId ?? fresh[0].restaurantId,
          tableId: table?.id ?? null,
          waiterId: waiter.id,
          subtotal,
          total: subtotal, // NGN — no tax/dispatch fee in_restaurant
          trackerCode: generateTrackerCode(),
          notes: body.notes,
          items: {
            create: orderLines.map((l) => ({
              menuItemId: l.menuItemId,
              name: l.name,
              quantity: l.quantity,
              unitPrice: l.unitPrice,
              lineTotal: l.lineTotal,
            })),
          },
        },
        include: { items: true },
      });

      await tx.user.update({
        where: { id: waiter.id },
        data: { waiterStatus: 'occupied' },
      });

      await tx.orderStatusEvent.create({
        data: {
          orderId: order.id,
          fromStatus: null,
          toStatus: 'placed',
          actorUserId: req.auth.sub,
          actorRole: 'customer',
        },
      });

      return order;
    });

    createdId = result.id;
    return res.status(201).json({ order: orderFromRow(result, result.items) });
  } catch (err) {
    if (err.code === 'P2002' && err.meta?.target?.includes('tracker_code')) {
      // Extremely unlikely with a 4-char base32, but retry-once would live here.
      return next(new HttpError(500, 'tracker_collision', 'Tracker code collision — please retry.'));
    }
    return next(err);
  } finally {
    if (createdId) publishOrder(createdId);
  }
});

module.exports = router;