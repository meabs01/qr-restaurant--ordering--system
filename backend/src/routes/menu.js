'use strict';

const path = require('path');
const fs = require('fs');
const { Router } = require('express');
const { z } = require('zod');
const multer = require('multer');

const prisma = require('../prisma');
const { HttpError } = require('../errors');
const { requireAuth, requireRole } = require('../middleware/auth');

const router = Router();

// Image uploads land in backend/uploads/, served statically from /uploads.
// Filenames are timestamp + random suffix to avoid collisions; the stored
// `imageUrl` is the relative path so it resolves on any host (dev or Render).
const UPLOAD_DIR = path.join(__dirname, '..', '..', 'uploads');
if (!fs.existsSync(UPLOAD_DIR)) fs.mkdirSync(UPLOAD_DIR, { recursive: true });

const upload = multer({
  storage: multer.diskStorage({
    destination: (_req, _file, cb) => cb(null, UPLOAD_DIR),
    filename: (_req, file, cb) => {
      const ext = path.extname(file.originalname || '').toLowerCase() || '.jpg';
      const safe = `menu-${Date.now()}-${Math.round(Math.random() * 1e9)}${ext}`;
      cb(null, safe);
    },
  }),
  limits: { fileSize: 5 * 1024 * 1024 }, // 5 MB
  fileFilter: (_req, file, cb) => {
    // Accept by content-type OR by file extension. Some Android image pickers
    // send the bytes with a generic/empty content-type but a correct filename,
    // so falling back to the extension keeps legit uploads from being rejected.
    const okType = /^image\/(jpe?g|png|webp|gif)$/i.test(file.mimetype);
    const ext = path.extname(file.originalname || '').toLowerCase().replace('.', '');
    const okExt = ['jpg', 'jpeg', 'png', 'webp', 'gif'].includes(ext);
    if (okType || okExt) return cb(null, true);
    cb(new HttpError(400, 'invalid_image', 'Image must be JPG, PNG, WEBP, or GIF.'));
  },
});

function menuItemFromRow(row) {
  return {
    id: row.id,
    restaurantId: row.restaurantId,
    name: row.name,
    description: row.description,
    price: row.price === null || row.price === undefined ? null : Number(row.price),
    imageUrl: row.imageUrl,
    category: row.category,
    available: row.available,
    stock: row.stock,
    lowStockThreshold: row.lowStockThreshold,
    updatedAt: row.updatedAt,
  };
}

// Public-ish read for any authenticated user (only `available=true` items).
router.get('/', requireAuth, async (_req, res, next) => {
  try {
    const items = await prisma.menuItem.findMany({
      where: { available: true },
      orderBy: [{ category: 'asc' }, { name: 'asc' }],
    });
    return res.json({ items: items.map(menuItemFromRow) });
  } catch (err) {
    return next(err);
  }
});

// Browse via a customer's share token. No auth required — a friend with
// the QR/link can see the menu without signing up.
router.get('/share/:token', async (req, res, next) => {
  try {
    const owner = await prisma.user.findUnique({
      where: { menuShareToken: req.params.token },
      select: { id: true, role: true, isActive: true, restaurantId: true },
    });
    if (!owner || owner.role !== 'customer' || !owner.isActive) {
      throw new HttpError(404, 'invalid_token', 'That share link is not recognised.');
    }
    const items = await prisma.menuItem.findMany({
      where: { available: true },
      orderBy: [{ category: 'asc' }, { name: 'asc' }],
    });
    return res.json({
      owner: { id: owner.id },
      items: items.map(menuItemFromRow),
    });
  } catch (err) {
    return next(err);
  }
});

// Admin: list all items including unavailable.
router.get('/admin', requireAuth, requireRole('admin'), async (_req, res, next) => {
  try {
    const items = await prisma.menuItem.findMany({
      orderBy: [{ category: 'asc' }, { name: 'asc' }],
    });
    return res.json({ items: items.map(menuItemFromRow) });
  } catch (err) {
    return next(err);
  }
});

const menuItemSchema = z.object({
  name: z.string().min(1).max(120),
  description: z.string().max(2000).optional(),
  price: z.number().nonnegative(),
  // Relative path (e.g. /uploads/menu-...) or a full URL — both stored as-is.
  imageUrl: z.string().max(500).optional().nullable(),
  category: z.string().max(60).optional().nullable(),
  available: z.boolean().optional(),
  stock: z.number().int().nonnegative().optional(),
  lowStockThreshold: z.number().int().nonnegative().optional(),
});

// Admin: upload a food image. Returns the relative URL to store on the item.
// The image is optional end-to-end — items without one render a placeholder.
router.post(
  '/admin/upload-image',
  requireAuth,
  requireRole('admin'),
  upload.single('image'),
  (req, res, next) => {
    try {
      if (!req.file) {
        throw new HttpError(400, 'no_image', 'Attach an image file.');
      }
      return res.json({ imageUrl: `/uploads/${req.file.filename}` });
    } catch (err) {
      return next(err);
    }
  },
);

router.post('/admin', requireAuth, requireRole('admin'), async (req, res, next) => {
  try {
    const body = menuItemSchema.parse(req.body);
    const restaurant = await prisma.restaurant.findFirstOrThrow();
    const created = await prisma.menuItem.create({
      data: {
        restaurantId: restaurant.id,
        name: body.name,
        description: body.description,
        price: body.price,
        imageUrl: body.imageUrl ?? null,
        category: body.category ?? null,
        available: body.available ?? true,
        stock: body.stock ?? 0,
        lowStockThreshold: body.lowStockThreshold ?? 5,
      },
    });
    return res.status(201).json({ item: menuItemFromRow(created) });
  } catch (err) {
    return next(err);
  }
});

router.patch('/admin/:id', requireAuth, requireRole('admin'), async (req, res, next) => {
  try {
    const body = menuItemSchema.partial().parse(req.body);
    const updated = await prisma.menuItem.update({
      where: { id: req.params.id },
      data: body,
    });
    return res.json({ item: menuItemFromRow(updated) });
  } catch (err) {
    if (err && err.code === 'P2025') {
      return next(new HttpError(404, 'not_found', 'No such menu item.'));
    }
    return next(err);
  }
});

router.delete('/admin/:id', requireAuth, requireRole('admin'), async (req, res, next) => {
  try {
    await prisma.menuItem.delete({ where: { id: req.params.id } });
    return res.json({ ok: true });
  } catch (err) {
    if (err && err.code === 'P2025') {
      return next(new HttpError(404, 'not_found', 'No such menu item.'));
    }
    return next(err);
  }
});

module.exports = router;