'use strict';

/**
 * Email sender. If SMTP_URL is configured, sends via nodemailer-style URL.
 * Otherwise falls back to logging the message — useful for development /
 * school-project deployments where SMTP isn't set up yet.
 *
 * The mail transport is intentionally simple (just SMTP via the `smtp`
 * package) so we don't need a heavyweight mail dependency tree.
 */

const nodemailer = require('nodemailer');

const config = require('../config');

let _transport = null;

function transport() {
  if (_transport) return _transport;
  if (!config.smtp.url) return null;
  _transport = nodemailer.createTransport(config.smtp.url);
  return _transport;
}

async function sendEmail({ to, subject, text, html }) {
  const tx = transport();
  if (!tx) {
    // eslint-disable-next-line no-console
    console.log(
      `[email-fallback] to=${to} subject=${subject}\n${text || (html ? html.replace(/<[^>]+>/g, '') : '')}`,
    );
    return { delivered: false, reason: 'smtp_not_configured' };
  }
  const info = await tx.sendMail({
    from: config.smtp.from,
    to,
    subject,
    text,
    html,
  });
  return { delivered: true, messageId: info.messageId };
}

function verificationCodeEmail({ code, fullName }) {
  return {
    subject: 'Your Melodian verification code',
    text:
      `Hi ${fullName},\n\n` +
      `Your Melodian verification code is: ${code}\n\n` +
      `It expires in ${config.verification.codeTtl} hours. Enter it in the app to finish creating your account.\n\n` +
      `If you did not request this, ignore this email.`,
  };
}

module.exports = { sendEmail, verificationCodeEmail };