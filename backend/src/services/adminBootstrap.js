'use strict';

const prisma = require('../prisma');
const config = require('../config');
const { hashPassword } = require('../utils/passwords');

/**
 * Auto-create the admin on server start if `ADMIN_EMAIL` + `ADMIN_PASSWORD`
 * are set in the environment AND no admin user exists yet (locked-in spec).
 *
 * Idempotent — calling this on every server start is safe.
 */
async function ensureAdminExists() {
  if (!config.admin.email || !config.admin.password) {
    return { created: false, reason: 'admin_env_not_set' };
  }
  const existing = await prisma.user.findFirst({ where: { role: 'admin' } });
  if (existing) {
    return { created: false, reason: 'admin_already_exists', adminId: existing.id };
  }
  const passwordHash = await hashPassword(config.admin.password);
  const admin = await prisma.user.create({
    data: {
      email: config.admin.email.toLowerCase(),
      passwordHash,
      role: 'admin',
      fullName: config.admin.fullName,
      emailVerified: true,
      isActive: true,
    },
  });
  // eslint-disable-next-line no-console
  console.log(`[admin-bootstrap] Created admin ${admin.email} (id=${admin.id})`);
  return { created: true, adminId: admin.id };
}

module.exports = { ensureAdminExists };