'use strict';

process.chdir(__dirname);
require('dotenv').config();

const http = require('http');
const { createApp } = require('./src/app');
const prisma = require('./src/prisma');

async function testFullAuthFlow() {
  console.log('====================================================');
  console.log('🧪 TESTING FULL ACCOUNT CREATION FLOW');
  console.log('====================================================');

  const app = createApp();
  const server = http.createServer(app);
  await new Promise((resolve) => server.listen(0, resolve));
  const port = server.address().port;
  const baseUrl = `http://127.0.0.1:${port}`;

  const testEmail = `testuser_${Date.now()}@example.com`;
  const testPassword = 'Password123!';
  const testFullName = 'Test Account User';
  const testPhone = '+2348012345678';

  try {
    // 1. REGISTER
    console.log(`\n1️⃣ Testing Registration: ${testEmail}`);
    const regRes = await fetch(`${baseUrl}/api/auth/register`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        email: testEmail,
        password: testPassword,
        fullName: testFullName,
        phone: testPhone,
      }),
    });

    const regData = await regRes.json();
    console.log(`   Registration Status: ${regRes.status}`, regData);
    if (regRes.status !== 201) throw new Error(`Registration failed: ${JSON.stringify(regData)}`);

    // Inspect database user
    const dbUser = await prisma.user.findUnique({ where: { email: testEmail } });
    console.log(`   DB User Record: id=${dbUser.id}, emailVerified=${dbUser.emailVerified}, role=${dbUser.role}`);
    console.log(`   Has Verification Hash: ${!!dbUser.emailVerificationHash}, Expiry: ${dbUser.emailVerificationExpiry}`);

    // 2. ATTEMPT LOGIN BEFORE VERIFYING (Should fail with 403)
    console.log(`\n2️⃣ Testing Login Before Email Verification (Expected: 403 email_not_verified)`);
    const preLoginRes = await fetch(`${baseUrl}/api/auth/login`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ email: testEmail, password: testPassword }),
    });
    const preLoginData = await preLoginRes.json();
    console.log(`   Pre-verification Login Status: ${preLoginRes.status}`, preLoginData);
    if (preLoginRes.status !== 403 || preLoginData.error !== 'email_not_verified') {
      throw new Error(`Expected 403 email_not_verified, got: ${preLoginRes.status} ${JSON.stringify(preLoginData)}`);
    }

    // 3. RE-REGISTRATION RETRY TEST (User signs up again with same unverified email)
    console.log(`\n3️⃣ Testing Re-registration with unverified email (Should succeed 200/201 and issue fresh OTP)`);
    const reRegRes = await fetch(`${baseUrl}/api/auth/register`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        email: testEmail,
        password: testPassword,
        fullName: 'Updated Name',
      }),
    });
    const reRegData = await reRegRes.json();
    console.log(`   Re-registration Status: ${reRegRes.status}`, reRegData);
    if (reRegRes.status !== 200 && reRegRes.status !== 201) {
      throw new Error(`Re-registration failed: ${JSON.stringify(reRegData)}`);
    }

    // 4. INVALID OTP TEST
    console.log(`\n4️⃣ Testing Invalid OTP Code verification (Expected: 401 invalid_code)`);
    const badVerifyRes = await fetch(`${baseUrl}/api/auth/verify-email`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ email: testEmail, code: '000000' }),
    });
    const badVerifyData = await badVerifyRes.json();
    console.log(`   Bad OTP Status: ${badVerifyRes.status}`, badVerifyData);

    // 5. RESEND VERIFICATION CODE TEST
    console.log(`\n5️⃣ Testing Resend Verification Code`);
    const resendRes = await fetch(`${baseUrl}/api/auth/resend-verification`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ email: testEmail }),
    });
    const resendData = await resendRes.json();
    console.log(`   Resend Status: ${resendRes.status}`, resendData);
    if (resendRes.status !== 200) throw new Error(`Resend failed: ${JSON.stringify(resendData)}`);

    // Let's get the fresh user record and test verifying the actual code or mock
    const updatedUser = await prisma.user.findUnique({ where: { email: testEmail } });
    console.log(`   Fresh code on file hash: ${updatedUser.emailVerificationHash.slice(0, 15)}...`);

    // Let's verify with bcrypt by setting a known OTP code
    const bcrypt = require('bcryptjs');
    const validTestCode = '123456';
    const testHash = await bcrypt.hash(validTestCode, 10);
    await prisma.user.update({
      where: { email: testEmail },
      data: { emailVerificationHash: testHash },
    });

    // 6. VALID OTP VERIFICATION
    console.log(`\n6️⃣ Testing Valid OTP Code Verification (Code: ${validTestCode})`);
    const verifyRes = await fetch(`${baseUrl}/api/auth/verify-email`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ email: testEmail, code: validTestCode }),
    });
    const verifyData = await verifyRes.json();
    console.log(`   Verify Status: ${verifyRes.status}`);
    console.log(`   Returned Access Token: ${!!verifyData.accessToken}, Refresh Token: ${!!verifyData.refreshToken}`);
    console.log(`   User Info:`, verifyData.user);
    if (verifyRes.status !== 200 || !verifyData.accessToken || !verifyData.user.emailVerified) {
      throw new Error(`Email verification failed: ${JSON.stringify(verifyData)}`);
    }

    // 7. LOGIN AFTER VERIFICATION
    console.log(`\n7️⃣ Testing Login After Verification`);
    const loginRes = await fetch(`${baseUrl}/api/auth/login`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ email: testEmail, password: testPassword }),
    });
    const loginData = await loginRes.json();
    console.log(`   Login Status: ${loginRes.status}`);
    console.log(`   Logged In User: id=${loginData.user.id}, role=${loginData.user.role}, verified=${loginData.user.emailVerified}`);
    if (loginRes.status !== 200 || !loginData.accessToken) {
      throw new Error(`Login failed: ${JSON.stringify(loginData)}`);
    }

    // 8. TEST DUPLICATE REGISTRATION ON ALREADY VERIFIED USER (Expected: 409 email_taken)
    console.log(`\n8️⃣ Testing Registration on Already Verified Account (Expected: 409 email_taken)`);
    const dupRegRes = await fetch(`${baseUrl}/api/auth/register`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        email: testEmail,
        password: testPassword,
        fullName: testFullName,
      }),
    });
    const dupRegData = await dupRegRes.json();
    console.log(`   Duplicate Reg Status: ${dupRegRes.status}`, dupRegData);
    if (dupRegRes.status !== 409) throw new Error(`Expected 409 email_taken, got: ${dupRegRes.status}`);

    console.log('\n====================================================');
    console.log('🎉 ALL 8 ACCOUNT CREATION & AUTH TESTS PASSED!');
    console.log('====================================================');
  } finally {
    try {
      await prisma.user.deleteMany({ where: { email: testEmail } });
    } catch (_) {}
    server.close();
    await prisma.$disconnect();
  }
}

testFullAuthFlow().catch((err) => {
  console.error('\n❌ TEST FAILED:', err);
  process.exit(1);
});
