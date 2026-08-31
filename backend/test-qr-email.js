'use strict';

/**
 * End-to-end QR Code Generation & SMTP Email Delivery Verification Test.
 * Tests:
 * 1. QR Code PNG buffer & CID inline image generation
 * 2. Order Receipt HTML formatting with embedded QR code
 * 3. Table QR Card HTML formatting with embedded printable QR code
 * 4. SMTP transport verification with Gmail credentials
 * 5. Live email dispatch with QR code attachments
 *
 * Run with: node test-qr-email.js
 */

process.chdir(__dirname);
require('dotenv').config();

const nodemailer = require('nodemailer');
const config = require('./src/config');
const {
  generateQrBuffer,
  orderReceiptQrEmail,
  tableQrEmail,
  menuQrEmail,
  sendEmail,
} = require('./src/services/email');

const TARGET_EMAIL = process.argv[2] || 'timothypererat2004@gmail.com';

async function runTests() {
  console.log('====================================================');
  console.log('🧪 MELODIAN BACKEND QR CODE EMAILING TEST SUITE');
  console.log('====================================================\n');

  // Test 1: Generate Raw QR Buffer
  console.log('▶ [1/4] Testing QR Code Buffer Generation...');
  const sampleToken = 'melodian_sample_token_1234567890';
  const qrBuffer = await generateQrBuffer(sampleToken, { width: 300 });
  if (!qrBuffer || !Buffer.isBuffer(qrBuffer) || qrBuffer.length < 100) {
    throw new Error('Failed to generate valid QR code PNG buffer.');
  }
  console.log(`✅ QR Buffer generated successfully (${qrBuffer.length} bytes PNG)\n`);

  // Test 2: Build Order Receipt Email with Embedded QR
  console.log('▶ [2/4] Testing Order Receipt QR Email Builder...');
  const mockOrder = {
    id: '123e4567-e89b-12d3-a456-426614174000',
    orderType: 'in_restaurant',
    status: 'payment_confirmed',
    trackerCode: 'MLD-TEST',
    receiptToken: 'rcpt_hmac_sample_token_for_verification_only',
    subtotal: 8500.0,
    total: 8500.0,
    placedAt: new Date(),
    table: { label: 'Table 4 (VIP)' },
    items: [
      { name: 'Jollof Rice with Grilled Chicken', quantity: 2, unitPrice: 3500.0, lineTotal: 7000.0 },
      { name: 'Fresh Hibiscus Zobo Drink', quantity: 3, unitPrice: 500.0, lineTotal: 1500.0 },
    ],
  };

  const receiptEmail = await orderReceiptQrEmail({
    order: mockOrder,
    customerName: 'Test Customer',
    restaurantName: 'Melodian Prime Diner',
  });

  if (!receiptEmail.attachments || receiptEmail.attachments.length === 0) {
    throw new Error('Order Receipt email missing QR code attachment.');
  }
  if (!receiptEmail.html.includes('cid:order-receipt-qrcode')) {
    throw new Error('Order Receipt HTML missing CID image reference.');
  }
  console.log(`✅ Order Receipt QR Email generated (${receiptEmail.html.length} bytes HTML, ${receiptEmail.attachments[0].content.length} bytes QR)\n`);

  // Test 3: Build Table QR Card Email
  console.log('▶ [3/4] Testing Table QR Card Email Builder...');
  const mockTable = {
    label: 'Table 7 (Garden Terrace)',
    qrToken: 'tbl_garden_terrace_secure_token_99',
  };
  const tableEmail = await tableQrEmail({
    table: mockTable,
    restaurant: { name: 'Melodian Prime Diner' },
    recipientEmail: TARGET_EMAIL,
  });
  if (!tableEmail.attachments || tableEmail.attachments.length === 0) {
    throw new Error('Table QR email missing QR code attachment.');
  }
  console.log(`✅ Table QR Email generated (${tableEmail.html.length} bytes HTML, ${tableEmail.attachments[0].content.length} bytes QR)\n`);

  // Test 4: SMTP Transport & Live Delivery
  console.log('▶ [4/4] Testing SMTP Transport & Sending Live QR Code Email...');
  console.log(`   SMTP URL : ${config.smtp.url ? config.smtp.url.replace(/:[^:@]+@/, ':***@') : 'NOT CONFIGURED'}`);
  console.log(`   From     : ${config.smtp.from}`);
  console.log(`   To       : ${TARGET_EMAIL}`);

  if (!config.smtp.url) {
    console.log('⚠️ SMTP_URL not set — running in fallback mode.');
    return;
  }

  const tx = nodemailer.createTransport(config.smtp.url);
  await tx.verify();
  console.log('✅ SMTP Connection verified successfully with mail server!');

  console.log('   Sending live Order Receipt with embedded QR code...');
  const receiptResult = await sendEmail({
    to: TARGET_EMAIL,
    ...receiptEmail,
  });
  console.log(`✅ Live Receipt QR Email delivered! Message ID: ${receiptResult.messageId}`);

  console.log('   Sending live Table QR Card email...');
  const tableResult = await sendEmail({
    to: TARGET_EMAIL,
    ...tableEmail,
  });
  console.log(`✅ Live Table QR Email delivered! Message ID: ${tableResult.messageId}`);

  console.log('\n====================================================');
  console.log('🎉 ALL QR CODE EMAILING TESTS PASSED PERFECTLY!');
  console.log(`📨 Check your inbox at ${TARGET_EMAIL} to view the beautiful QR code emails.`);
  console.log('====================================================');
}

runTests().catch((err) => {
  console.error('\n❌ QR Code Email Test Failed:', err);
  process.exit(1);
});
