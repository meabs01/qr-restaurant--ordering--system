'use strict';

/**
 * Live SMTP delivery test. Generates a fresh verification code, renders the
 * full email (subject + text + HTML) the same way the signup endpoint would,
 * and ships it to rexzytimothy2022@gmail.com. Prints the SMTP server's
 * acceptance response so we know for sure it left the door.
 *
 * Run with: node test-email.js
 */

process.chdir(__dirname);

const nodemailer = require('nodemailer');
const crypto = require('crypto');
require('dotenv').config();
const config = require('./src/config');
const { verificationCodeEmail } = require('./src/services/email');

const TARGET_EMAIL = 'rexzytimothy2022@gmail.com';
const FULL_NAME = 'Rexzy Timothy';

// Generate a fresh 6-digit code (same logic the auth route uses)
const code = crypto.randomInt(0, 1_000_000).toString().padStart(6, '0');
const { subject, text, html } = verificationCodeEmail({ code, fullName: FULL_NAME });

(async () => {
  if (!config.smtp.url) {
    console.error('❌ SMTP_URL is not configured. Cannot send.');
    process.exit(1);
  }

  console.log('--- SMTP TEST DELIVERY ---');
  console.log('SMTP_URL:', config.smtp.url.replace(/:[^:@]+@/, ':***@'));
  console.log('FROM    :', config.smtp.from);
  console.log('TO      :', TARGET_EMAIL);
  console.log('SUBJECT :', subject);
  console.log('CODE    :', code);
  console.log('TEXT bytes :', text.length);
  console.log('HTML bytes :', html.length);
  console.log('');

  const tx = nodemailer.createTransport(config.smtp.url);

  // Verify the connection first — Gmail auth problems surface here, not
  // silently on sendMail.
  try {
    await tx.verify();
    console.log('✅ SMTP transport verified — credentials accepted by Gmail');
  } catch (e) {
    console.error('❌ SMTP verify failed:', e.message);
    console.error('   → Check SMTP_URL (user/password), Gmail app password, and 2FA status.');
    process.exit(1);
  }

  try {
    const info = await tx.sendMail({
      from: config.smtp.from,
      to: TARGET_EMAIL,
      subject,
      text,
      html,
    });
    console.log('✅ Email sent.');
    console.log('   messageId :', info.messageId);
    console.log('   accepted  :', JSON.stringify(info.accepted));
    console.log('   rejected  :', JSON.stringify(info.rejected));
    console.log('   response  :', info.response);
    console.log('');
    console.log('Check', TARGET_EMAIL, 'inbox (and Spam) for the code:', code);
  } catch (e) {
    console.error('❌ sendMail failed:', e.message);
    process.exit(1);
  }
})();
