'use strict';

const { Router } = require('express');
const { z } = require('zod');

const prisma = require('../prisma');
const { HttpError } = require('../errors');
const { requireAuth, requireRole } = require('../middleware/auth');

const router = Router();

function waiterPublic(row) {
  return {
    id: row.id,
    fullName: row.fullName,
    status: row.waiterStatus,
    profilePic: row.waiterProfilePic,
  };
}

// Customer-facing: list waiters with status='free' so the customer can
// pick one at in-restaurant checkout. Only active waiters are returned.
router.get('/free', requireAuth, async (_req, res, next) => {
  try {
    const waiters = await prisma.user.findMany({
      where: {
        role: 'waiter',
        isActive: true,
        waiterStatus: 'free',
      },
      orderBy: { fullName: 'asc' },
    });
    return res.json({ waiters: waiters.map(waiterPublic) });
  } catch (err) {
    return next(err);
  }
});

// Waiter: set my own status (free/occupied/offline). Atomic update — uses
// the row's `where` clause plus `data` so concurrent writes are serialised
// by Postgres.
const statusSchema = z.object({
  status: z.enum(['free', 'occupied', 'offline']),
});

router.post('/me/status', requireAuth, requireRole('waiter'), async (req, res, next) => {
  try {
    const { status } = statusSchema.parse(req.body);
    const updated = await prisma.user.update({
      where: { id: req.auth.sub },
      data: { waiterStatus: status },
    });
    return res.json({ waiter: waiterPublic(updated) });
  } catch (err) {
    return next(err);
  }
});

// Waiter: list my in_restaurant orders that are awaiting me (i.e. where
// status=placed/payment_confirmed/preparing/ready).
router.get('/me/orders', requireAuth, requireRole('waiter'), async (req, res, next) => {
  try {
    const orders = await prisma.order.findMany({
      where: {
        waiterId: req.auth.sub,
        orderType: 'in_restaurant',
        status: { in: ['placed', 'payment_confirmed', 'preparing', 'ready'] },
      },
      orderBy: { placedAt: 'asc' },
    });
    return res.json({ orders });
  } catch (err) {
    return next(err);
  }
});

module.exports = router;