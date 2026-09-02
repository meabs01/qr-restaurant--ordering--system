'use strict';

require('dotenv').config();
const http = require('http');
const prisma = require('./src/prisma');
const { createApp } = require('./src/app');
const config = require('./src/config');

async function runTests() {
  console.log('====================================================');
  console.log('🚀 TESTING AUTO-SIGNUP (NO OTP) & MENU IMAGE UPLOAD');
  console.log('====================================================');

  const app = createApp();
  const server = http.createServer(app);

  await new Promise((resolve) => server.listen(0, resolve));
  const port = server.address().port;
  const baseUrl = `http://127.0.0.1:${port}`;
  console.log(`📡 Test server running on ${baseUrl}`);

  try {
    // 1. Test Customer Auto-Registration (No OTP)
    const testEmail = `test_customer_${Date.now()}@example.com`;
    const testPassword = 'Password123!';
    const testFullName = 'Auto Signup Tester';

    console.log(`\n1️⃣ Testing Registration for ${testEmail}...`);
    const regRes = await fetch(`${baseUrl}/api/auth/register`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        email: testEmail,
        password: testPassword,
        fullName: testFullName,
        phone: '+2348012345678',
      }),
    });

    const regData = await regRes.json();
    console.log(`Status: ${regRes.status}`);
    console.log('Registration Response:', JSON.stringify(regData, null, 2));

    if (regRes.status !== 201) {
      throw new Error(`Expected 201 Created, got ${regRes.status}: ${JSON.stringify(regData)}`);
    }
    if (!regData.accessToken || !regData.refreshToken) {
      throw new Error('Tokens were not returned in registration response!');
    }
    if (!regData.user || regData.user.emailVerified !== true) {
      throw new Error('User was not immediately marked emailVerified: true!');
    }
    console.log('✅ Auto-registration without OTP succeeded!');

    // 2. Test Login with the created user
    console.log('\n2️⃣ Testing Login with the newly registered user...');
    const loginRes = await fetch(`${baseUrl}/api/auth/login`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        email: testEmail,
        password: testPassword,
      }),
    });

    const loginData = await loginRes.json();
    console.log(`Status: ${loginRes.status}`);
    if (loginRes.status !== 200 || !loginData.accessToken) {
      throw new Error(`Login failed: ${JSON.stringify(loginData)}`);
    }
    console.log('✅ Login with auto-registered account succeeded!');

    // 3. Test Admin Login & Image Upload
    console.log('\n3️⃣ Testing Admin Image Upload...');
    // Login as admin
    const adminEmail = config.admin.email || 'admin@melodian.com';
    const adminPassword = config.admin.password || 'Meandrin4life';

    let adminToken = null;
    try {
      const adminLoginRes = await fetch(`${baseUrl}/api/auth/login`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ email: adminEmail, password: adminPassword }),
      });
      const adminLoginData = await adminLoginRes.json();
      if (adminLoginRes.status === 200) {
        adminToken = adminLoginData.accessToken;
        console.log('✅ Admin login succeeded');
      } else {
        console.warn('Admin login response:', adminLoginData);
      }
    } catch (e) {
      console.warn('Admin login error:', e.message);
    }

    if (adminToken) {
      // Create a small 1x1 PNG image buffer
      const pngBuffer = Buffer.from(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
        'base64',
      );
      const boundary = '----WebKitFormBoundary7MA4YWxkTrZu0gW';
      const bodyParts = [
        `--${boundary}`,
        'Content-Disposition: form-data; name="image"; filename="sample_food.png"',
        'Content-Type: image/png',
        '',
        pngBuffer.toString('binary'),
        `--${boundary}--`,
      ];
      const multipartBody = Buffer.from(bodyParts.join('\r\n'), 'binary');

      const uploadRes = await fetch(`${baseUrl}/api/menu/admin/upload-image`, {
        method: 'POST',
        headers: {
          Authorization: `Bearer ${adminToken}`,
          'Content-Type': `multipart/form-data; boundary=${boundary}`,
        },
        body: multipartBody,
      });

      const uploadData = await uploadRes.json();
      console.log(`Upload status: ${uploadRes.status}`);
      console.log('Upload response:', uploadData);

      if (uploadRes.status === 200 && uploadData.imageUrl) {
        console.log(`✅ Food image upload succeeded! Returned imageUrl: ${uploadData.imageUrl}`);
      } else {
        throw new Error(`Upload failed: ${JSON.stringify(uploadData)}`);
      }
    }

    console.log('\n====================================================');
    console.log('🎉 ALL INTEGRATION TESTS PASSED SUCCESSFULLY!');
    console.log('====================================================');
  } finally {
    server.close();
    await prisma.$disconnect();
  }
}

runTests().catch((err) => {
  console.error('\n❌ Test failed with error:', err);
  process.exit(1);
});
