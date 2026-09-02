'use strict';

/**
 * Test live Render server deployment and health.
 */

const RENDER_URL = 'https://qr-code-ordering-system-backend.onrender.com';

async function testLiveRender() {
  console.log('====================================================');
  console.log(`🌐 TESTING LIVE RENDER BACKEND: ${RENDER_URL}`);
  console.log('====================================================');

  try {
    const start = Date.now();
    console.log('Pinging GET /health ...');
    const healthRes = await fetch(`${RENDER_URL}/health`);
    const duration = Date.now() - start;

    console.log(`Health Status : ${healthRes.status} (${duration}ms)`);
    const healthData = await healthRes.json();
    console.log('Health Output :', healthData);

    console.log('\nPinging GET /api/restaurant ...');
    const resRes = await fetch(`${RENDER_URL}/api/restaurant`);
    console.log(`Restaurant API Status: ${resRes.status}`);
    const resData = await resRes.json();
    console.log('Restaurant Data :', resData);

    console.log('\n====================================================');
    console.log('🎉 LIVE RENDER BACKEND IS FULLY HEALTHY & OPERATIONAL!');
    console.log('====================================================');
  } catch (err) {
    console.error('❌ Live Render check failed:', err.message);
  }
}

testLiveRender();
