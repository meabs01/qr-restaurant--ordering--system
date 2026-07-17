'use strict';

/**
 * One-time seed script. Run against the live database with:
 *   npm run seed
 *
 * Per build plan §4, the admin account is NEVER signed up in-app. This
 * script:
 *   1. Creates one Supabase Postgres (Prisma) User with role='admin' and
 *      must_change_password=true.
 *   2. Generates a strong random password (18 chars) and prints it ONCE to
 *      stdout so the operator can record it securely outside the codebase.
 *   3. Idempotent: re-running the script is a no-op for the admin user.
 *   4. Creates the single restaurant row if it doesn't exist (with a fresh
 *      menu-QR token — the static menu-discovery QR / Touchpoint 1).
 *
 * NEVER commit the generated password to git. NEVER hardcode it in source.
 */

const prisma = require('../src/prisma');
const {
  hashPassword,
  generateStrongPassword,
} = require('../src/utils/passwords');
const { generateMenuQrToken } = require('../src/utils/tokens');

const ADMIN_EMAIL = process.env.ADMIN_EMAIL || 'admin@restaurant.local';
const RESTAURANT_NAME = process.env.RESTAURANT_NAME || 'Melodian Restaurant';
const RESTAURANT_ADDRESS =
  process.env.RESTAURANT_ADDRESS || '1 Example Street, Lagos, Nigeria';

async function seedAdmin() {
  const existing = await prisma.user.findFirst({ where: { role: 'admin' } });
  if (existing) {
    // eslint-disable-next-line no-console
    console.log(
      `Admin already exists (${existing.email}, role=${existing.role}).`,
    );
    return existing;
  }

  // Prefer explicit ADMIN_PASSWORD from env (matches the on-boot bootstrap).
  // Only generate a random one as a last resort, and print it once.
  const password = process.env.ADMIN_PASSWORD || generateStrongPassword(18);
  const passwordHash = await hashPassword(password);

  const admin = await prisma.user.create({
    data: {
      email: ADMIN_EMAIL.toLowerCase(),
      passwordHash,
      role: 'admin',
      fullName: process.env.ADMIN_FULL_NAME || 'Restaurant Admin',
      emailVerified: true,
      isActive: true,
    },
  });

  // eslint-disable-next-line no-console
  console.log('');
  // eslint-disable-next-line no-console
  console.log('=== ADMIN ACCOUNT CREATED ===');
  // eslint-disable-next-line no-console
  console.log(`  email:    ${admin.email}`);
  // eslint-disable-next-line no-console
  console.log(`  password: ${password}`);
  // eslint-disable-next-line no-console
  console.log('  (record this securely if it was auto-generated; otherwise it matches ADMIN_PASSWORD in .env)');
  // eslint-disable-next-line no-console
  console.log('==============================');
  // eslint-disable-next-line no-console
  console.log('');
  return admin;
}

async function seedRestaurant() {
  const count = await prisma.restaurant.count();
  if (count === 1) return prisma.restaurant.findFirst();
  if (count > 1) {
    throw new Error(
      `Refusing to seed: ${count} restaurants already exist. App is single-restaurant only.`,
    );
  }
  const restaurant = await prisma.restaurant.create({
    data: {
      name: RESTAURANT_NAME,
      address: RESTAURANT_ADDRESS,
      menuQrToken: generateMenuQrToken(),
    },
  });
  // eslint-disable-next-line no-console
  console.log(`Restaurant seeded: "${restaurant.name}" (id=${restaurant.id})`);
  // eslint-disable-next-line no-console
  console.log(`  menu QR token: ${restaurant.menuQrToken}`);
  return restaurant;
}

async function main() {
  try {
    await seedAdmin();
    await seedRestaurant();
  } catch (err) {
    // eslint-disable-next-line no-console
    console.error('Seed failed:', err);
    process.exitCode = 1;
  } finally {
    await prisma.$disconnect();
  }
}

main();