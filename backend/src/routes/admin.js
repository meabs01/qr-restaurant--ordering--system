'use strict';

const { Router } = require('express');
const { z } = require('zod');

const prisma = require('../prisma');
const { HttpError } = require('../errors');
const { requireAuth, requireRole } = require('../middleware/auth');
const { hashPassword } = require('../utils/passwords');
const { generateStrongPassword } = require('../utils/passwords');

const router = Router();

// All routes here are admin-only.
router.use(requireAuth, requireRole('admin'));

// ---- List users --------------------------------------------------------------
router.get('/users', async (req, res, next) => {
  try {
    const role = req.query.role;
    const where = role ? { role } : {};
    const users = await prisma.user.findMany({
      where,
      orderBy: { createdAt: 'desc' },
      select: {
        id: true,
        email: true,
        role: true,
        fullName: true,
        phone: true,
        isActive: true,
        emailVerified: true,
        waiterStatus: true,
        vehicleType: true,
        baseRate: true,
        perKmRate: true,
        avgDeliveryMinutes: true,
        rating: true,
        totalDeliveries: true,
        dispatcherAvailability: true,
        createdAt: true,
      },
    });
    return res.json({ users });
  } catch (err) {
    return next(err);
  }
});

// ---- Create dispatcher or waiter --------------------------------------------
const createStaffSchema = z
  .object({
    role: z.enum(['dispatcher', 'waiter']),
    fullName: z.string().min(1).max(120),
    email: z.string().email().optional(),
    phone: z.string().min(7).max(20).optional(),
    password: z.string().min(8).max(128).optional(),
    // Dispatcher-only
    vehicleType: z.enum(['bicycle', 'motorcycle', 'car']).optional(),
    baseRate: z.number().nonnegative().optional(),
    perKmRate: z.number().nonnegative().optional(),
    avgDeliveryMinutes: z.number().int().positive().optional(),
  })
  .superRefine((val, ctx) => {
    if (val.role === 'dispatcher') {
      if (!val.vehicleType) {
        ctx.addIssue({ path: ['vehicleType'], code: 'custom', message: 'vehicleType is required for dispatchers' });
      }
      if (val.baseRate === undefined) {
        ctx.addIssue({ path: ['baseRate'], code: 'custom', message: 'baseRate is required for dispatchers' });
      }
    }
  });

router.post('/users', async (req, res, next) => {
  try {
    const body = createStaffSchema.parse(req.body);
    const email = body.email ? body.email.toLowerCase() : null;
    const generatedPassword = body.password || generateStrongPassword(14);
    const passwordHash = await hashPassword(generatedPassword);

    if (email) {
      const existing = await prisma.user.findUnique({ where: { email } });
      if (existing) throw new HttpError(409, 'email_taken', 'An account with that email already exists.');
    }

    const user = await prisma.user.create({
      data: {
        email: email || `${body.role}_${Date.now()}@melodian.local`,
        passwordHash,
        role: body.role,
        fullName: body.fullName,
        phone: body.phone,
        emailVerified: true, // admin creates them; treat as pre-verified
        isActive: true,
        // Dispatcher-only fields
        ...(body.role === 'dispatcher'
          ? {
              vehicleType: body.vehicleType,
              baseRate: body.baseRate,
              perKmRate: body.perKmRate ?? 0,
              avgDeliveryMinutes: body.avgDeliveryMinutes ?? 30,
              dispatcherAvailability: 'offline',
            }
          : {}),
        // Waiter-only fields
        ...(body.role === 'waiter' ? { waiterStatus: 'offline' } : {}),
      },
    });

    return res.status(201).json({
      user: {
        id: user.id,
        email: user.email,
        role: user.role,
        fullName: user.fullName,
      },
      // Returned once so the admin can hand it to the staff member; never
      // logged or stored in plaintext beyond the bcrypt hash.
      initialPassword: generatedPassword,
    });
  } catch (err) {
    return next(err);
  }
});

// ---- Deactivate / reactivate -------------------------------------------------
router.patch('/users/:id/active', async (req, res, next) => {
  try {
    const id = req.params.id;
    const { isActive } = z.object({ isActive: z.boolean() }).parse(req.body);
    const user = await prisma.user.findUnique({ where: { id } });
    if (!user) throw new HttpError(404, 'user_not_found', 'No such user.');
    if (user.role === 'admin') {
      throw new HttpError(400, 'cannot_modify_admin', 'Cannot change admin active state.');
    }
    const updated = await prisma.user.update({ where: { id }, data: { isActive } });
    return res.json({ ok: true, user: { id: updated.id, isActive: updated.isActive } });
  } catch (err) {
    return next(err);
  }
});

// ---- Reset password ----------------------------------------------------------
const resetPwSchema = z.object({ newPassword: z.string().min(8).max(128) });

router.post('/users/:id/reset-password', async (req, res, next) => {
  try {
    const id = req.params.id;
    const { newPassword } = resetPwSchema.parse(req.body);
    const user = await prisma.user.findUnique({ where: { id } });
    if (!user) throw new HttpError(404, 'user_not_found', 'No such user.');
    const passwordHash = await hashPassword(newPassword);
    await prisma.user.update({ where: { id }, data: { passwordHash } });
    // Revoke all their refresh tokens so any leaked JWT can no longer be rotated.
    await prisma.refreshToken.updateMany({
      where: { userId: id, revokedAt: null },
      data: { revokedAt: new Date() },
    });
    return res.json({ ok: true });
  } catch (err) {
    return next(err);
  }
});

module.exports = router;