'use strict';

/**
 * Signup OTP Verification Delivery Test.
 * Tests sending a real 6-digit OTP verification code email via SMTP.
 */

process.chdir(__dirname);
require('dotenv').config();

const crypto = require('crypto');
const config = require('./src/config');
const { verificationCodeEmail, sendEmail } = require('./src/services/email');

const TARGET_EMAIL = process.argv[2] || 'timothypererat2004@gmail.com';
const FULL_NAME = 'Timothy Pererat';

async function testSignupOtp() {
  console.log('====================================================');
  console.log('🧪 TESTING SIGNUP OTP EMAIL DELIVERY');
  console.log('====================================================');

  const otpCode = crypto.randomInt(0, 1_000_000).toString().padStart(6, '0');
  console.log(`Generated 6-digit Signup OTP: ${otpCode}`);

  const emailData = verificationCodeEmail({
    code: otpCode,
    fullName: FULL_NAME,
  });

  console.log(`Email Subject: ${emailData.subject}`);
  console.log(`Sending to: ${TARGET_EMAIL}...`);

  const result = await sendEmail({
    to: TARGET_EMAIL,
    ...emailData,
  });

  if (result.delivered) {
    console.log(`✅ Signup OTP Email successfully delivered via SMTP!`);
    console.log(`   Message ID : ${result.messageId}`);
    console.log(`   Response   : ${result.response}`);
    console.log(`\n📨 Check ${TARGET_EMAIL} for the OTP code: ${otpCode}`);
  } else {
    console.log(`⚠️ Email fell back to console log (SMTP not configured).`);
  }
}

testSignupOtp().catch((err) => {
  console.error('❌ Failed:', err);
  process.exit(1);
});
