'use strict';

const { Router } = require('express');

const prisma = require('../prisma');
const { HttpError } = require('../errors');
const { requireAuth, requireRole } = require('../middleware/auth');

const router = Router();

router.use(requireAuth, requireRole('admin'));

router.get('/analytics', async (_req, res, next) => {
  try {
    const restaurant = await prisma.restaurant.findFirstOrThrow();
    const now = new Date();
    const sevenDaysAgo = new Date(now.getTime() - 7 * 24 * 60 * 60 * 1000);

    const [revenueRow, todayCount, allCount, inProgressCount, lowStock] = await Promise.all([
      prisma.order.aggregate({
        _sum: { total: true },
        where: { restaurantId: restaurant.id, status: { in: ['completed', 'delivered', 'served'] } },
      }),
      prisma.order.count({
        where: { restaurantId: restaurant.id, placedAt: { gte: new Date(now.setHours(0, 0, 0, 0)) } },
      }),
      prisma.order.count({ where: { restaurantId: restaurant.id } }),
      prisma.order.count({
        where: {
          restaurantId: restaurant.id,
          status: { in: ['placed', 'payment_confirmed', 'preparing', 'ready', 'dispatched', 'out_for_delivery'] },
        },
      }),
      prisma.menuItem.findMany({
        where: { restaurantId: restaurant.id, available: true, stock: { lte: 5 } },
        orderBy: { stock: 'asc' },
        take: 10,
      }),
    ]);

    return res.json({
      restaurant: { id: restaurant.id, name: restaurant.name },
      totalRevenue: Number(revenueRow._sum.total ?? 0),
      todayCount,
      allCount,
      inProgressCount,
      lowStock: lowStock.map((m) => ({
        id: m.id,
        name: m.name,
        stock: m.stock,
        lowStockThreshold: m.lowStockThreshold,
      })),
    });
  } catch (err) {
    return next(err);
  }
});

router.get('/orders', async (_req, res, next) => {
  try {
    const restaurant = await prisma.restaurant.findFirstOrThrow();
    const orders = await prisma.order.findMany({
      where: { restaurantId: restaurant.id },
      include: { table: true, waiter: true, dispatcher: true, customer: true },
      orderBy: { placedAt: 'desc' },
      take: 100,
    });
    return res.json({
      orders: orders.map((o) => ({
        id: o.id,
        orderType: o.orderType,
        status: o.status,
        trackerCode: o.trackerCode,
        tableLabel: o.table?.label ?? null,
        waiterName: o.waiter?.fullName ?? null,
        dispatcherName: o.dispatcher?.fullName ?? null,
        customerName: o.customer.fullName,
        customerPhone: o.customer.phone,
        total: Number(o.total),
        placedAt: o.placedAt,
      })),
    });
  } catch (err) {
    return next(err);
  }
});

module.exports = router;