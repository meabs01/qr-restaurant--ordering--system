'use strict';

const { Router } = require('express');

const prisma = require('../prisma');
const { HttpError } = require('../errors');
const { requireAuth, requireRole } = require('../middleware/auth');
const { generateMenuQrToken } = require('../utils/tokens');

const router = Router();

// Build plan §0: there is exactly one restaurant. Throwing on !=1 row keeps
// the invariant honest instead of silently picking one.
async function fetchSingleRestaurant() {
  const count = await prisma.restaurant.count();
  if (count === 0) {
    throw new HttpError(
      404,
      'restaurant_not_initialized',
      'No restaurant has been created yet. Run the seed script first.',
    );
  }
  if (count > 1) {
    throw new HttpError(
      500,
      'invariant_violation',
      'Multiple restaurants found; this app is single-restaurant only.',
    );
  }
  return prisma.restaurant.findFirstOrThrow();
}

router.get('/', requireAuth, async (_req, res, next) => {
  try {
    const restaurant = await fetchSingleRestaurant();
    return res.json({ restaurant });
  } catch (err) {
    return next(err);
  }
});

router.post(
  '/menu-qr/regenerate',
  requireAuth,
  requireRole('admin'),
  async (_req, res, next) => {
    try {
      const restaurant = await fetchSingleRestaurant();
      const updated = await prisma.restaurant.update({
        where: { id: restaurant.id },
        data: { menuQrToken: generateMenuQrToken() },
      });
      return res.json({ restaurant: updated });
    } catch (err) {
      return next(err);
    }
  },
);

const { z } = require('zod');
const emailMenuQrSchema = z.object({
  email: z.string().email().optional(),
});

router.post(
  '/menu-qr/email',
  requireAuth,
  requireRole('admin'),
  async (req, res, next) => {
    try {
      const body = emailMenuQrSchema.parse(req.body || {});
      const restaurant = await fetchSingleRestaurant();
      const adminUser = await prisma.user.findUnique({ where: { id: req.auth.sub } });
      const targetEmail = body.email || adminUser?.email || req.auth.email;

      if (!targetEmail) {
        throw new HttpError(400, 'missing_email', 'No target email address provided.');
      }

      const { menuQrEmail, sendEmail } = require('../services/email');
      const emailContent = await menuQrEmail({
        restaurant,
        recipientEmail: targetEmail,
      });

      const result = await sendEmail({
        to: targetEmail,
        ...emailContent,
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
  },
);

module.exports = router;