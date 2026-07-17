'use strict';

const { Router } = require('express');

const prisma = require('../prisma');
const { requireAuth, requireRole } = require('../middleware/auth');

const router = Router();

function dispatcherPublic(row) {
  return {
    id: row.id,
    fullName: row.fullName,
    vehicleType: row.vehicleType,
    baseRate: Number(row.baseRate ?? 0),
    perKmRate: Number(row.perKmRate ?? 0),
    avgDeliveryMinutes: row.avgDeliveryMinutes,
    rating: Number(row.rating ?? 5),
    totalDeliveries: row.totalDeliveries ?? 0,
    availability: row.dispatcherAvailability,
  };
}

// Customer-facing: list of dispatchers currently available for remote orders.
router.get('/available', requireAuth, async (_req, res, next) => {
  try {
    const list = await prisma.user.findMany({
      where: {
        role: 'dispatcher',
        isActive: true,
        dispatcherAvailability: 'available',
      },
      orderBy: [{ rating: 'desc' }, { totalDeliveries: 'desc' }],
    });
    return res.json({ dispatchers: list.map(dispatcherPublic) });
  } catch (err) {
    return next(err);
  }
});

// Dispatcher self-service: toggle availability.
const availSchema = require('zod').z.object({
  availability: require('zod').z.enum(['available', 'busy', 'offline']),
});

router.post('/me/availability', requireAuth, requireRole('dispatcher'), async (req, res, next) => {
  try {
    const { availability } = availSchema.parse(req.body);
    const updated = await prisma.user.update({
      where: { id: req.auth.sub },
      data: { dispatcherAvailability: availability },
    });
    return res.json({ dispatcher: dispatcherPublic(updated) });
  } catch (err) {
    return next(err);
  }
});

// Dispatcher: orders assigned to me.
router.get('/orders', requireAuth, requireRole('dispatcher'), async (req, res, next) => {
  try {
    const orders = await prisma.order.findMany({
      where: {
        dispatcherId: req.auth.sub,
        orderType: 'remote',
        status: { in: ['payment_confirmed', 'preparing', 'dispatched', 'out_for_delivery'] },
      },
      include: { items: true, customer: true },
      orderBy: { placedAt: 'asc' },
    });
    return res.json({
      orders: orders.map((o) => ({
        id: o.id,
        orderType: o.orderType,
        status: o.status,
        trackerCode: o.trackerCode,
        customerName: o.customer.fullName,
        customerPhone: o.customer.phone,
        deliveryAddress: o.deliveryAddress,
        distanceKm: o.distanceKm === null ? null : Number(o.distanceKm),
        dispatchFee: o.dispatchFee === null ? null : Number(o.dispatchFee),
        total: Number(o.total),
        items: o.items.map((i) => ({ name: i.name, quantity: i.quantity })),
        placedAt: o.placedAt,
      })),
    });
  } catch (err) {
    return next(err);
  }
});

module.exports = router;