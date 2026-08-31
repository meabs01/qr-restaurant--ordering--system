'use strict';

process.chdir(__dirname);
require('dotenv').config();

const { PrismaClient } = require('@prisma/client');

async function testConnection(url, label) {
  console.log(`\nTesting ${label}:`);
  console.log(`URL: ${url.replace(/:[^:@]+@/, ':***@')}`);
  const client = new PrismaClient({
    datasources: { db: { url } },
  });
  try {
    const res = await client.$queryRaw`SELECT 1 as connected, NOW() as current_time`;
    console.log(`✅ SUCCESS on ${label}!`, res);
    return true;
  } catch (err) {
    console.log(`❌ FAILED on ${label}:`, err.message);
    return false;
  } finally {
    await client.$disconnect();
  }
}

(async () => {
  const baseSession = 'postgresql://postgres.eenkvzcgwqgmcuhvvffh:Melodian2026@aws-0-eu-west-1.pooler.supabase.com:5432/postgres';
  const baseTx = 'postgresql://postgres.eenkvzcgwqgmcuhvvffh:Melodian2026@aws-0-eu-west-1.pooler.supabase.com:6543/postgres?pgbouncer=true';
  const direct = 'postgresql://postgres:Melodian2026@db.eenkvzcgwqgmcuhvvffh.supabase.co:5432/postgres';

  await testConnection(baseSession, 'Port 5432 (Session Mode Pooler)');
  await testConnection(baseSession + '?sslmode=require', 'Port 5432 (Session Mode with sslmode=require)');
  await testConnection(baseTx, 'Port 6543 (Transaction Mode Pooler)');
  await testConnection(baseTx + '&sslmode=require', 'Port 6543 (Transaction Mode with sslmode=require)');
  await testConnection(direct, 'Direct Host (db.eenkvzcgwqgmcuhvvffh.supabase.co:5432)');
})();
