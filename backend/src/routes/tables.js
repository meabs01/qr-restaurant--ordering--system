'use strict';

const { Router } = require('express');
const { z } = require('zod');

const prisma = require('../prisma');
const { HttpError } = require('../errors');
const { requireAuth, requireRole } = require('../middleware/auth');
const { generateTableQrToken } = require('../utils/tokens');

const router = Router();

function tableFromRow(row) {
  return {
    id: row.id,
    restaurantId: row.restaurantId,
    label: row.label,
    qrToken: row.qrToken,
    isActive: row.isActive,
    createdAt: row.createdAt,
  };
}

// Admin: list all tables.
router.get('/admin', requireAuth, requireRole('admin'), async (_req, res, next) => {
  try {
    const tables = await prisma.restaurantTable.findMany({
      orderBy: [{ label: 'asc' }],
    });
    return res.json({ tables: tables.map(tableFromRow) });
  } catch (err) {
    return next(err);
  }
});

// Admin: create a table and issue its QR token.
const createTableSchema = z.object({
  label: z.string().min(1).max(60),
});

router.post('/admin', requireAuth, requireRole('admin'), async (req, res, next) => {
  try {
    const body = createTableSchema.parse(req.body);
    const restaurant = await prisma.restaurant.findFirstOrThrow();
    const table = await prisma.restaurantTable.create({
      data: {
        restaurantId: restaurant.id,
        label: body.label,
        qrToken: generateTableQrToken(),
        isActive: true,
      },
    });
    return res.status(201).json({ table: tableFromRow(table) });
  } catch (err) {
    if (err && err.code === 'P2002') {
      return next(new HttpError(409, 'duplicate_label', 'A table with that label already exists.'));
    }
    return next(err);
  }
});

// Admin: regenerate a table's QR token (handy if the old card is lost).
router.post('/admin/:id/regenerate-qr', requireAuth, requireRole('admin'), async (req, res, next) => {
  try {
    const updated = await prisma.restaurantTable.update({
      where: { id: req.params.id },
      data: { qrToken: generateTableQrToken() },
    });
    return res.json({ table: tableFromRow(updated) });
  } catch (err) {
    if (err && err.code === 'P2025') {
      return next(new HttpError(404, 'not_found', 'No such table.'));
    }
    return next(err);
  }
});

// Admin: email table QR code card to specified email address or current admin.
const emailTableQrSchema = z.object({
  email: z.string().email().optional(),
});

router.post('/admin/:id/email-qr', requireAuth, requireRole('admin'), async (req, res, next) => {
  try {
    const body = emailTableQrSchema.parse(req.body || {});
    const table = await prisma.restaurantTable.findUnique({
      where: { id: req.params.id },
      include: { restaurant: true },
    });
    if (!table) throw new HttpError(404, 'not_found', 'No such table.');

    const adminUser = await prisma.user.findUnique({ where: { id: req.auth.sub } });
    const targetEmail = body.email || adminUser?.email || req.auth.email;

    if (!targetEmail) {
      throw new HttpError(400, 'missing_email', 'No target email address provided.');
    }

    const { tableQrEmail, sendEmail } = require('../services/email');
    const emailContent = await tableQrEmail({
      table,
      restaurant: table.restaurant,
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
});

// Admin: deactivate a table (soft delete — keeps order history intact).
router.patch('/admin/:id/active', requireAuth, requireRole('admin'), async (req, res, next) => {
  try {
    const { isActive } = z.object({ isActive: z.boolean() }).parse(req.body);
    const updated = await prisma.restaurantTable.update({
      where: { id: req.params.id },
      data: { isActive },
    });
    return res.json({ table: tableFromRow(updated) });
  } catch (err) {
    if (err && err.code === 'P2025') {
      return next(new HttpError(404, 'not_found', 'No such table.'));
    }
    return next(err);
  }
});

// Public: look up a table by its QR token. Used when a customer scans the
// QR card on the table — app calls this to attach a `tableId` to the
// session, then opens the menu. No auth required: scanning a QR is enough.
router.get('/lookup/:token', async (req, res, next) => {
  try {
    const table = await prisma.restaurantTable.findUnique({
      where: { qrToken: req.params.token },
    });
    if (!table || !table.isActive) {
      throw new HttpError(404, 'invalid_token', 'That table QR is not recognised.');
    }
    return res.json({
      table: {
        id: table.id,
        restaurantId: table.restaurantId,
        label: table.label,
      },
    });
  } catch (err) {
    return next(err);
  }
});

module.exports = router;