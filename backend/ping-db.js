'use strict';

/**
 * Backend Database Connectivity Ping Script.
 * Runs queryRaw `SELECT 1` and queries key table counts.
 */

process.chdir(__dirname);
require('dotenv').config();

const { PrismaClient } = require('@prisma/client');
const prisma = new PrismaClient();

async function pingDatabase() {
  console.log('====================================================');
  console.log('📡 PINGING DATABASE FROM BACKEND');
  console.log('====================================================');

  const dbUrl = process.env.DATABASE_URL || '';
  const maskedUrl = dbUrl.replace(/:[^:@]+@/, ':***@');
  console.log(`Connecting to: ${maskedUrl}\n`);

  const startTime = Date.now();
  try {
    const pingResult = await prisma.$queryRaw`SELECT 1 as connected, NOW() as current_time, current_database() as db_name, version() as version`;
    const latency = Date.now() - startTime;

    console.log(`✅ DB PING SUCCESSFUL! (Latency: ${latency}ms)`);
    console.log('Database Details:', pingResult);

    const [userCount, restaurantCount, tableCount, menuCount, orderCount] = await Promise.all([
      prisma.user.count(),
      prisma.restaurant.count(),
      prisma.restaurantTable.count(),
      prisma.menuItem.count(),
      prisma.order.count(),
    ]);

    console.log('\n📊 Live Database Table Counts:');
    console.log(`   • Users        : ${userCount}`);
    console.log(`   • Restaurants  : ${restaurantCount}`);
    console.log(`   • Tables       : ${tableCount}`);
    console.log(`   • Menu Items   : ${menuCount}`);
    console.log(`   • Orders       : ${orderCount}`);
    console.log('\n====================================================');
    console.log('🎉 DATABASE IS FULLY ACTIVE AND REACHABLE!');
    console.log('====================================================');
  } catch (err) {
    const latency = Date.now() - startTime;
    console.error(`❌ DB PING FAILED (after ${latency}ms):`);
    console.error(`   Error Code    : ${err.code || 'N/A'}`);
    console.error(`   Error Message : ${err.message}`);
    console.log('\n💡 Troubleshooting Tips:');
    console.log('1. Check if the Supabase project is active or paused (free-tier projects pause when idle).');
    console.log('2. Verify DATABASE_URL in backend/.env has the correct password and host.');
    console.log('3. Ensure port 5432 / 6543 pooler access is enabled.');
    process.exit(1);
  } finally {
    await prisma.$disconnect();
  }
}

pingDatabase();
