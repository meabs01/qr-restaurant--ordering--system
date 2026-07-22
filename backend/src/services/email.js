'use strict';

/**
 * Email sender. If SMTP_URL is configured, sends via nodemailer.
 * Otherwise falls back to logging the message — useful for development /
 * school-project deployments where SMTP isn't set up yet.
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

// ---- Verification code email -------------------------------------------------

function verificationCodeEmail({ code, fullName }) {
  return {
    subject: 'Your Melodian verification code',
    text:
      `Hi ${fullName},\n\n` +
      `Your Melodian verification code is: ${code}\n\n` +
      `It expires in ${config.verification.codeTtl} hours. Enter it in the app to finish creating your account.\n\n` +
      `If you did not request this, ignore this email.`,
    html: renderVerificationHtml({ code, fullName }),
  };
}

/**
 * Branded HTML email for OTP delivery. Inline-styled for maximum client
 * compatibility (Gmail, Outlook, Apple Mail, etc. strip <style> tags).
 */
function renderVerificationHtml({ code, fullName }) {
  const firstName = (fullName || 'there').split(' ')[0];
  const ttlHours = config.verification.codeTtl;

  return `<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="UTF-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
  <meta http-equiv="X-UA-Compatible" content="IE=edge">
  <title>Your Melodian verification code</title>
</head>
<body style="margin:0;padding:0;background-color:#f4f5f7;font-family:-apple-system,BlinkMacSystemFont,'Segoe UI',Roboto,Helvetica,Arial,sans-serif;">
  <!-- Preheader (hidden preview text shown in inbox) -->
  <div style="display:none;max-height:0;overflow:hidden;opacity:0;color:transparent;height:0;width:0;">
    Your Melodian verification code is ${code}. Enter it in the app to finish creating your account.
  </div>

  <table role="presentation" width="100%" cellpadding="0" cellspacing="0" style="background-color:#f4f5f7;">
    <tr>
      <td align="center" style="padding:32px 16px;">

        <!-- Main card -->
        <table role="presentation" width="560" cellpadding="0" cellspacing="0" style="max-width:560px;width:100%;background-color:#ffffff;border-radius:16px;overflow:hidden;box-shadow:0 2px 8px rgba(0,0,0,0.06);">

          <!-- Header band -->
          <tr>
            <td style="background:linear-gradient(135deg,#ff6b35 0%,#f7931e 100%);background-color:#ff6b35;padding:28px 40px;text-align:center;">
              <h1 style="margin:0;color:#ffffff;font-size:24px;font-weight:700;letter-spacing:0.5px;">
                🍽️ Melodian
              </h1>
              <p style="margin:6px 0 0;color:#ffffff;font-size:13px;opacity:0.92;">
                Scan. Order. Enjoy.
              </p>
            </td>
          </tr>

          <!-- Body -->
          <tr>
            <td style="padding:40px 40px 16px 40px;">
              <h2 style="margin:0 0 8px;color:#1a1a1a;font-size:20px;font-weight:600;">
                Verify your email
              </h2>
              <p style="margin:0 0 24px;color:#5f6b7a;font-size:15px;line-height:1.6;">
                Hi ${escapeHtml(firstName)}, welcome to Melodian! Use the code below to finish creating your
                account and start ordering from your favourite restaurants.
              </p>

              <!-- Code box -->
              <table role="presentation" width="100%" cellpadding="0" cellspacing="0">
                <tr>
                  <td style="background-color:#fff7ed;border:1px dashed #ffb27a;border-radius:12px;padding:24px;text-align:center;">
                    <p style="margin:0 0 6px;color:#9a3412;font-size:12px;font-weight:600;text-transform:uppercase;letter-spacing:1px;">
                      Your verification code
                    </p>
                    <div style="font-size:38px;font-weight:700;color:#c2410c;letter-spacing:10px;font-family:'Courier New',Courier,monospace;">
                      ${code}
                    </div>
                  </td>
                </tr>
              </table>

              <p style="margin:20px 0 0;color:#5f6b7a;font-size:13px;line-height:1.6;">
                Enter this code in the app to verify your email address.
                <strong style="color:#1a1a1a;">This code expires in ${ttlHours} hours.</strong>
              </p>
            </td>
          </tr>

          <!-- Divider + security note -->
          <tr>
            <td style="padding:8px 40px 32px 40px;">
              <table role="presentation" width="100%" cellpadding="0" cellspacing="0" style="border-top:1px solid #eef0f3;">
                <tr>
                  <td style="padding-top:24px;">
                    <p style="margin:0 0 6px;color:#94a0ad;font-size:12px;line-height:1.6;">
                      🔒 If you didn't create a Melodian account, you can safely ignore this email — no
                      action is needed.
                    </p>
                    <p style="margin:0;color:#94a0ad;font-size:12px;line-height:1.6;">
                      Never share this code with anyone. Melodian will never ask for it.
                    </p>
                  </td>
                </tr>
              </table>
            </td>
          </tr>
        </table>

        <!-- Footer -->
        <table role="presentation" width="560" cellpadding="0" cellspacing="0" style="max-width:560px;width:100%;">
          <tr>
            <td align="center" style="padding:24px 16px 8px 16px;color:#94a0ad;font-size:12px;line-height:1.6;">
              &copy; ${currentYear()} Melodian. All rights reserved.<br>
              This is an automated message — please do not reply.
            </td>
          </tr>
        </table>

      </td>
    </tr>
  </table>
</body>
</html>`;
}

function escapeHtml(str) {
  return String(str)
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;')
    .replace(/'/g, '&#39;');
}

// Year is resolved at module-eval time (server boot), not per-email, which
// keeps Date.now() out of the hot path — fine for a copyright line.
const _year = new Date().getFullYear();
function currentYear() {
  return _year;
}

module.exports = { sendEmail, verificationCodeEmail };
