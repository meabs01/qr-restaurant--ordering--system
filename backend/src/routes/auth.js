'use strict';

const { Router } = require('express');
const crypto = require('crypto');
const bcrypt = require('bcryptjs');
const { z } = require('zod');

const prisma = require('../prisma');
const { HttpError } = require('../errors');
const { signAccessToken, requireAuth } = require('../middleware/auth');
const { hashPassword, verifyPassword } = require('../utils/passwords');
const {
  generateRefreshToken,
  hashRefreshToken,
  refreshTokenExpiry,
} = require('../utils/refreshTokens');
const { sendEmail, verificationCodeEmail } = require('../services/email');
const config = require('../config');

const router = Router();

// ---- Helpers -----------------------------------------------------------------

function generateMenuShareToken() {
  return `mst_${crypto.randomBytes(24).toString('base64url')}`;
}

function generateTrackerCode() {
  // MLD-XXXX (4 base32 chars → ~1M combinations; collision-safe for an MVP)
  const alphabet = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
  const bytes = crypto.randomBytes(4);
  let out = 'MLD-';
  for (const b of bytes) out += alphabet[b % alphabet.length];
  return out;
}

function generateVerificationCode() {
  // 6-digit numeric code, leading zeros allowed
  const n = crypto.randomInt(0, 1_000_000);
  return n.toString().padStart(6, '0');
}

async function issueRefreshToken(userId) {
  const raw = generateRefreshToken();
  const tokenHash = hashRefreshToken(raw);
  await prisma.refreshToken.create({
    data: { userId, tokenHash, expiresAt: refreshTokenExpiry() },
  });
  return raw;
}

function publicUser(user) {
  return {
    id: user.id,
    email: user.email,
    role: user.role,
    fullName: user.fullName,
    phone: user.phone,
    emailVerified: user.emailVerified,
    menuShareToken: user.menuShareToken,
    isActive: user.isActive,
    // Waiter
    waiterStatus: user.waiterStatus,
    waiterProfilePic: user.waiterProfilePic,
    // Dispatcher
    vehicleType: user.vehicleType,
    baseRate: user.baseRate,
    perKmRate: user.perKmRate,
    avgDeliveryMinutes: user.avgDeliveryMinutes,
    rating: user.rating,
    totalDeliveries: user.totalDeliveries,
    dispatcherAvailability: user.dispatcherAvailability,
  };
}

// ---- Schemas -----------------------------------------------------------------

const registerSchema = z.object({
  email: z.string().email().max(254),
  password: z.string().min(8, 'Password must be at least 8 characters').max(128),
  fullName: z.string().min(1, 'Full name is required').max(120),
  phone: z.string().max(25).optional().nullable().or(z.literal('')),
});

const verifyEmailSchema = z.object({
  email: z.string().email(),
  code: z.string().length(6),
});

const loginSchema = z.object({
  email: z.string().email(),
  password: z.string().min(1),
});

const refreshSchema = z.object({ refreshToken: z.string().min(1) });

const changePasswordSchema = z.object({
  oldPassword: z.string().min(1),
  newPassword: z.string().min(8).max(128),
});

const updateProfileSchema = z
  .object({
    fullName: z.string().min(1).max(120).optional(),
    phone: z.string().min(7).max(20).optional(),
  })
  .refine((v) => v.fullName !== undefined || v.phone !== undefined, {
    message: 'Provide at least one field to update.',
  });

// ---- Routes ------------------------------------------------------------------

// Customer self-signup. Two-step: register creates an unverified user, then
// /verify-email with the 6-digit code marks them verified and returns tokens.
router.post('/register', async (req, res, next) => {
  try {
    const body = registerSchema.parse(req.body);
    const email = body.email.toLowerCase();
    const existing = await prisma.user.findUnique({ where: { email } });

    if (existing) {
      if (existing.emailVerified) {
        throw new HttpError(409, 'email_taken', 'An account with that email already exists. Please log in.');
      }
      // If the user registered previously but has not verified their email yet,
      // update their password and issue a fresh verification OTP code.
      const code = generateVerificationCode();
      const codeHash = await bcrypt.hash(code, 10);
      const expiresAt = new Date(Date.now() + parseInt(config.verification.codeTtl, 10) * 3600 * 1000);
      const passwordHash = await hashPassword(body.password);

      const cleanPhone = body.phone && body.phone.trim().length > 0 ? body.phone.trim() : null;

      await prisma.user.update({
        where: { id: existing.id },
        data: {
          fullName: body.fullName.trim(),
          phone: cleanPhone,
          passwordHash,
          emailVerificationHash: codeHash,
          emailVerificationExpiry: expiresAt,
        },
      });

      try {
        await sendEmail({
          to: email,
          ...verificationCodeEmail({ code, fullName: body.fullName }),
        });
      } catch (e) {
        // eslint-disable-next-line no-console
        console.error('[register-retry] failed to send verification email:', e);
      }

      return res.status(200).json({
        message: 'verification_required',
        email,
        expiresAt: expiresAt.toISOString(),
        devCode: config.smtp.url ? undefined : code,
      });
    }

    const cleanPhone = body.phone && body.phone.trim().length > 0 ? body.phone.trim() : null;
    const code = generateVerificationCode();
    const codeHash = await bcrypt.hash(code, 10);
    const expiresAt = new Date(Date.now() + parseInt(config.verification.codeTtl, 10) * 3600 * 1000);

    const passwordHash = await hashPassword(body.password);
    const user = await prisma.user.create({
      data: {
        email,
        passwordHash,
        role: 'customer',
        fullName: body.fullName.trim(),
        phone: cleanPhone,
        emailVerified: false,
        emailVerificationHash: codeHash,
        emailVerificationExpiry: expiresAt,
        menuShareToken: generateMenuShareToken(),
      },
    });

    // Send OTP email
    try {
      await sendEmail({
        to: email,
        ...verificationCodeEmail({ code, fullName: body.fullName }),
      });
    } catch (e) {
      // eslint-disable-next-line no-console
      console.error('[register] failed to send verification email:', e);
    }

    return res.status(201).json({
      message: 'verification_required',
      email,
      expiresAt: expiresAt.toISOString(),
      devCode: config.smtp.url ? undefined : code,
    });
  } catch (err) {
    return next(err);
  }
});

router.post('/verify-email', async (req, res, next) => {
  try {
    const body = verifyEmailSchema.parse(req.body);
    const email = body.email.toLowerCase();
    const user = await prisma.user.findUnique({ where: { email } });
    if (!user) throw new HttpError(404, 'user_not_found', 'No such account.');
    if (user.emailVerified) {
      throw new HttpError(409, 'already_verified', 'Email is already verified.');
    }
    if (!user.emailVerificationHash || !user.emailVerificationExpiry) {
      throw new HttpError(400, 'no_code', 'No verification code on file. Please request a new one.');
    }
    if (user.emailVerificationExpiry < new Date()) {
      throw new HttpError(410, 'code_expired', 'Verification code expired. Please request a new one.');
    }
    const ok = await bcrypt.compare(body.code, user.emailVerificationHash);
    if (!ok) throw new HttpError(401, 'invalid_code', 'That code is incorrect.');

    const updated = await prisma.user.update({
      where: { id: user.id },
      data: {
        emailVerified: true,
        emailVerificationHash: null,
        emailVerificationExpiry: null,
      },
    });

    const accessToken = signAccessToken(updated);
    const refreshToken = await issueRefreshToken(updated.id);
    return res.json({ user: publicUser(updated), accessToken, refreshToken });
  } catch (err) {
    return next(err);
  }
});

router.post('/resend-verification', async (req, res, next) => {
  try {
    const { email } = z.object({ email: z.string().email() }).parse(req.body);
    const user = await prisma.user.findUnique({ where: { email: email.toLowerCase() } });
    if (!user) throw new HttpError(404, 'user_not_found', 'No such account.');
    if (user.emailVerified) {
      throw new HttpError(409, 'already_verified', 'Email is already verified.');
    }
    const code = generateVerificationCode();
    const codeHash = await bcrypt.hash(code, 10);
    const expiresAt = new Date(Date.now() + parseInt(config.verification.codeTtl, 10) * 3600 * 1000);
    await prisma.user.update({
      where: { id: user.id },
      data: { emailVerificationHash: codeHash, emailVerificationExpiry: expiresAt },
    });
    try {
      await sendEmail({
        to: user.email,
        ...verificationCodeEmail({ code, fullName: user.fullName }),
      });
    } catch (e) {
      // eslint-disable-next-line no-console
      console.error('[resend-verification] send failed:', e);
    }
    return res.json({
      message: 'code_resent',
      expiresAt: expiresAt.toISOString(),
      devCode: config.smtp.url ? undefined : code,
    });
  } catch (err) {
    return next(err);
  }
});

router.post('/login', async (req, res, next) => {
  try {
    const body = loginSchema.parse(req.body);
    const user = await prisma.user.findUnique({ where: { email: body.email.toLowerCase() } });
    if (!user || !user.isActive) {
      throw new HttpError(401, 'invalid_credentials', 'Email or password is incorrect.');
    }
    const ok = await verifyPassword(body.password, user.passwordHash);
    if (!ok) {
      throw new HttpError(401, 'invalid_credentials', 'Email or password is incorrect.');
    }
    // Customers must verify email before login completes (locked-in spec).
    if (user.role === 'customer' && !user.emailVerified) {
      throw new HttpError(403, 'email_not_verified', 'Please verify your email before logging in.');
    }
    const accessToken = signAccessToken(user);
    const refreshToken = await issueRefreshToken(user.id);
    return res.json({ user: publicUser(user), accessToken, refreshToken });
  } catch (err) {
    return next(err);
  }
});

router.post('/refresh', async (req, res, next) => {
  try {
    const { refreshToken } = refreshSchema.parse(req.body);
    const tokenHash = hashRefreshToken(refreshToken);
    const record = await prisma.refreshToken.findUnique({ where: { tokenHash } });
    if (!record || record.revokedAt || record.expiresAt < new Date()) {
      throw new HttpError(401, 'invalid_refresh', 'Refresh token is invalid or expired.');
    }
    await prisma.refreshToken.update({
      where: { id: record.id },
      data: { revokedAt: new Date() },
    });
    const user = await prisma.user.findUnique({ where: { id: record.userId } });
    if (!user || !user.isActive) {
      throw new HttpError(401, 'invalid_refresh', 'Refresh token is invalid or expired.');
    }
    const newAccessToken = signAccessToken(user);
    const newRefreshToken = await issueRefreshToken(user.id);
    return res.json({ accessToken: newAccessToken, refreshToken: newRefreshToken });
  } catch (err) {
    return next(err);
  }
});

router.post('/change-password', requireAuth, async (req, res, next) => {
  try {
    const body = changePasswordSchema.parse(req.body);
    const user = await prisma.user.findUnique({ where: { id: req.auth.sub } });
    if (!user) throw new HttpError(404, 'user_not_found', 'User no longer exists.');
    const ok = await verifyPassword(body.oldPassword, user.passwordHash);
    if (!ok) throw new HttpError(401, 'invalid_credentials', 'Current password is incorrect.');
    const passwordHash = await hashPassword(body.newPassword);
    await prisma.user.update({ where: { id: user.id }, data: { passwordHash } });
    return res.json({ ok: true });
  } catch (err) {
    return next(err);
  }
});

// ---- Forgot password (OTP reset) --------------------------------------------
// Reuses the email_verification_hash/expiry columns as the OTP store: the
// "request" step issues a code, the "reset" step verifies it and sets the new
// password. SMTP runs in mock mode (devCode returned) so the flow works
// without a mail server.
const forgotSchema = z.object({ email: z.string().email() });

const resetSchema = z.object({
  email: z.string().email(),
  code: z.string().length(6),
  newPassword: z.string().min(8).max(128),
});

router.post('/forgot-password', async (req, res, next) => {
  try {
    const { email } = forgotSchema.parse(req.body);
    const user = await prisma.user.findUnique({ where: { email: email.toLowerCase() } });
    // Always return the same shape to avoid account enumeration.
    if (!user) {
      return res.json({ message: 'reset_code_sent_if_account_exists' });
    }
    const code = generateVerificationCode();
    const codeHash = await bcrypt.hash(code, 10);
    const expiresAt = new Date(Date.now() + parseInt(config.verification.codeTtl, 10) * 3600 * 1000);
    await prisma.user.update({
      where: { id: user.id },
      data: { emailVerificationHash: codeHash, emailVerificationExpiry: expiresAt },
    });
    try {
      await sendEmail({ to: user.email, ...verificationCodeEmail({ code, fullName: user.fullName }) });
    } catch (e) {
      console.error('[forgot-password] send failed:', e); // eslint-disable-line no-console
    }
    return res.json({
      message: 'reset_code_sent_if_account_exists',
      devCode: config.smtp.url ? undefined : code,
    });
  } catch (err) {
    return next(err);
  }
});

router.post('/reset-password', async (req, res, next) => {
  try {
    const body = resetSchema.parse(req.body);
    const user = await prisma.user.findUnique({ where: { email: body.email.toLowerCase() } });
    if (!user) throw new HttpError(404, 'user_not_found', 'No such account.');
    if (!user.emailVerificationHash || !user.emailVerificationExpiry) {
      throw new HttpError(400, 'no_code', 'No reset code on file. Request a new one.');
    }
    if (user.emailVerificationExpiry < new Date()) {
      throw new HttpError(410, 'code_expired', 'Reset code expired. Request a new one.');
    }
    const ok = await bcrypt.compare(body.code, user.emailVerificationHash);
    if (!ok) throw new HttpError(401, 'invalid_code', 'That code is incorrect.');
    const passwordHash = await hashPassword(body.newPassword);
    await prisma.user.update({
      where: { id: user.id },
      data: { passwordHash, emailVerificationHash: null, emailVerificationExpiry: null },
    });
    return res.json({ ok: true });
  } catch (err) {
    return next(err);
  }
});

router.post('/logout', requireAuth, async (req, res, next) => {
  try {
    await prisma.refreshToken.updateMany({
      where: { userId: req.auth.sub, revokedAt: null },
      data: { revokedAt: new Date() },
    });
    return res.json({ ok: true });
  } catch (err) {
    return next(err);
  }
});

router.get('/me', requireAuth, async (req, res, next) => {
  try {
    const user = await prisma.user.findUnique({ where: { id: req.auth.sub } });
    if (!user) throw new HttpError(404, 'user_not_found', 'User no longer exists.');
    return res.json({ user: publicUser(user) });
  } catch (err) {
    return next(err);
  }
});

// Update the signed-in user's profile (full name + phone). Email is not
// editable here — changing it would require re-verification, which is out
// of scope for this endpoint.
router.patch('/me', requireAuth, async (req, res, next) => {
  try {
    const body = updateProfileSchema.parse(req.body);
    const existing = await prisma.user.findUnique({ where: { id: req.auth.sub } });
    if (!existing) throw new HttpError(404, 'user_not_found', 'User no longer exists.');
    if (body.phone != null) {
      const taken = await prisma.user.findFirst({
        where: { phone: body.phone, NOT: { id: req.auth.sub } },
      });
      if (taken) throw new HttpError(409, 'phone_taken', 'That phone number is already in use.');
    }
    const data = {};
    if (body.fullName !== undefined) data.fullName = body.fullName;
    if (body.phone !== undefined) data.phone = body.phone;
    const updated = await prisma.user.update({ where: { id: req.auth.sub }, data });
    return res.json({ user: publicUser(updated) });
  } catch (err) {
    return next(err);
  }
});

module.exports = router;