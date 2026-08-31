'use strict';

/**
 * Email sender & QR Code Emailing Service.
 * Supports:
 * - 6-digit OTP verification codes
 * - Branded Order Receipts with embedded scannable QR codes (CID inline images)
 * - Restaurant Table QR Code cards (for printing / table deployment)
 * - Menu Discovery & Share QR Code emails
 *
 * If SMTP_URL is configured, sends via nodemailer.
 * Otherwise logs to stdout (graceful fallback in dev).
 */

const nodemailer = require('nodemailer');
const QRCode = require('qrcode');
const config = require('../config');

let _transport = null;

function transport() {
  if (_transport) return _transport;
  if (!config.smtp.url) return null;
  _transport = nodemailer.createTransport(config.smtp.url);
  return _transport;
}

/**
 * Generate a PNG Buffer for any text/token to embed in emails as CID attachment.
 */
async function generateQrBuffer(text, options = {}) {
  return QRCode.toBuffer(text, {
    errorCorrectionLevel: options.errorCorrectionLevel || 'M',
    type: 'png',
    margin: options.margin !== undefined ? options.margin : 2,
    width: options.width || 360,
    color: {
      dark: options.darkColor || '#1a1a1a',
      light: options.lightColor || '#ffffff',
    },
  });
}

/**
 * Generate a base64 Data URL for fallback inline embedding.
 */
async function generateQrDataUrl(text, options = {}) {
  return QRCode.toDataURL(text, {
    errorCorrectionLevel: options.errorCorrectionLevel || 'M',
    margin: options.margin !== undefined ? options.margin : 2,
    width: options.width || 360,
    color: {
      dark: options.darkColor || '#1a1a1a',
      light: options.lightColor || '#ffffff',
    },
  });
}

/**
 * Sends an email with optional attachments.
 */
async function sendEmail({ to, subject, text, html, attachments = [] }) {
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
    attachments,
  });

  return { delivered: true, messageId: info.messageId, response: info.response };
}

// ---- Helper: Format Currency -------------------------------------------------
function formatNaira(amount) {
  const num = Number(amount) || 0;
  return `₦${num.toLocaleString('en-NG', { minimumFractionDigits: 2, maximumFractionDigits: 2 })}`;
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

function renderVerificationHtml({ code, fullName }) {
  const firstName = (fullName || 'there').split(' ')[0];
  const ttlHours = config.verification.codeTtl;

  return `<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="UTF-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
  <title>Your Melodian verification code</title>
</head>
<body style="margin:0;padding:0;background-color:#f4f5f7;font-family:-apple-system,BlinkMacSystemFont,'Segoe UI',Roboto,Helvetica,Arial,sans-serif;">
  <table role="presentation" width="100%" cellpadding="0" cellspacing="0" style="background-color:#f4f5f7;">
    <tr>
      <td align="center" style="padding:32px 16px;">
        <table role="presentation" width="560" cellpadding="0" cellspacing="0" style="max-width:560px;width:100%;background-color:#ffffff;border-radius:16px;overflow:hidden;box-shadow:0 2px 8px rgba(0,0,0,0.06);">
          <tr>
            <td style="background:linear-gradient(135deg,#ff6b35 0%,#f7931e 100%);background-color:#ff6b35;padding:28px 40px;text-align:center;">
              <h1 style="margin:0;color:#ffffff;font-size:24px;font-weight:700;">🍽️ Melodian</h1>
              <p style="margin:6px 0 0;color:#ffffff;font-size:13px;opacity:0.92;">Scan. Order. Enjoy.</p>
            </td>
          </tr>
          <tr>
            <td style="padding:40px 40px 16px 40px;">
              <h2 style="margin:0 0 8px;color:#1a1a1a;font-size:20px;font-weight:600;">Verify your email</h2>
              <p style="margin:0 0 24px;color:#5f6b7a;font-size:15px;line-height:1.6;">
                Hi ${escapeHtml(firstName)}, welcome to Melodian! Use the code below to finish creating your account.
              </p>
              <table role="presentation" width="100%" cellpadding="0" cellspacing="0">
                <tr>
                  <td style="background-color:#fff7ed;border:1px dashed #ffb27a;border-radius:12px;padding:24px;text-align:center;">
                    <p style="margin:0 0 6px;color:#9a3412;font-size:12px;font-weight:600;text-transform:uppercase;letter-spacing:1px;">Your verification code</p>
                    <div style="font-size:38px;font-weight:700;color:#c2410c;letter-spacing:10px;font-family:'Courier New',Courier,monospace;">${code}</div>
                  </td>
                </tr>
              </table>
              <p style="margin:20px 0 0;color:#5f6b7a;font-size:13px;line-height:1.6;">
                Enter this code in the app. <strong style="color:#1a1a1a;">Expires in ${ttlHours} hours.</strong>
              </p>
            </td>
          </tr>
          <tr>
            <td style="padding:8px 40px 32px 40px;">
              <table role="presentation" width="100%" cellpadding="0" cellspacing="0" style="border-top:1px solid #eef0f3;">
                <tr>
                  <td style="padding-top:24px;">
                    <p style="margin:0;color:#94a0ad;font-size:12px;line-height:1.6;">🔒 If you didn't create a Melodian account, you can safely ignore this email.</p>
                  </td>
                </tr>
              </table>
            </td>
          </tr>
        </table>
        <table role="presentation" width="560" cellpadding="0" cellspacing="0" style="max-width:560px;width:100%;">
          <tr>
            <td align="center" style="padding:24px 16px 8px 16px;color:#94a0ad;font-size:12px;">&copy; ${currentYear()} Melodian. All rights reserved.</td>
          </tr>
        </table>
      </td>
    </tr>
  </table>
</body>
</html>`;
}

// ---- Order Receipt Email with Embedded QR Code -------------------------------

/**
 * Builds an official, branded receipt email with the scannable QR code embedded.
 * The QR code can encode the HMAC receipt token, payment confirmation token, or tracker code.
 */
async function orderReceiptQrEmail({ order, customerName, restaurantName = 'Melodian Restaurant' }) {
  const tokenToEncode = order.receiptToken || order.trackerCode;
  const qrBuffer = await generateQrBuffer(tokenToEncode, { width: 360 });

  const itemsRows = (order.items || [])
    .map(
      (item) => `
      <tr>
        <td style="padding:10px 0;border-bottom:1px solid #f0f2f5;color:#1e293b;font-size:14px;">
          <strong style="color:#0f172a;">${escapeHtml(item.name || 'Item')}</strong>
          <div style="color:#64748b;font-size:12px;">Qty: ${item.quantity} &times; ${formatNaira(item.unitPrice)}</div>
        </td>
        <td align="right" style="padding:10px 0;border-bottom:1px solid #f0f2f5;color:#0f172a;font-weight:600;font-size:14px;">
          ${formatNaira(item.lineTotal || Number(item.unitPrice) * item.quantity)}
        </td>
      </tr>`,
    )
    .join('');

  const isRemote = order.orderType === 'remote';
  const tableOrAddress = isRemote
    ? `Delivery to: ${escapeHtml(order.deliveryAddress || 'Customer Address')}`
    : `Table: ${escapeHtml(order.table?.label || 'Dine-In')}`;

  const html = `<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="UTF-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
  <title>Receipt for Order ${escapeHtml(order.trackerCode)}</title>
</head>
<body style="margin:0;padding:0;background-color:#f8fafc;font-family:-apple-system,BlinkMacSystemFont,'Segoe UI',Roboto,Helvetica,Arial,sans-serif;">
  <table role="presentation" width="100%" cellpadding="0" cellspacing="0" style="background-color:#f8fafc;">
    <tr>
      <td align="center" style="padding:32px 16px;">
        <table role="presentation" width="580" cellpadding="0" cellspacing="0" style="max-width:580px;width:100%;background-color:#ffffff;border-radius:16px;overflow:hidden;box-shadow:0 4px 12px rgba(0,0,0,0.05);border:1px solid #e2e8f0;">
          
          <!-- Header -->
          <tr>
            <td style="background:linear-gradient(135deg,#ff6b35 0%,#ea580c 100%);background-color:#ff6b35;padding:30px 40px;text-align:center;">
              <h1 style="margin:0;color:#ffffff;font-size:24px;font-weight:800;letter-spacing:0.5px;">🍽️ ${escapeHtml(restaurantName)}</h1>
              <p style="margin:6px 0 0;color:#ffffff;font-size:13px;opacity:0.95;">Official Payment Receipt</p>
            </td>
          </tr>

          <!-- Receipt Details -->
          <tr>
            <td style="padding:32px 40px 20px 40px;">
              <table role="presentation" width="100%" cellpadding="0" cellspacing="0">
                <tr>
                  <td>
                    <div style="font-size:12px;color:#64748b;text-transform:uppercase;letter-spacing:1px;font-weight:600;">Tracker Code</div>
                    <div style="font-size:22px;color:#0f172a;font-weight:800;letter-spacing:1px;">${escapeHtml(order.trackerCode)}</div>
                  </td>
                  <td align="right">
                    <span style="background-color:#dcfce7;color:#166534;font-size:12px;font-weight:700;padding:6px 12px;border-radius:20px;text-transform:uppercase;">
                      ${escapeHtml((order.status || 'PAID').replace(/_/g, ' '))}
                    </span>
                  </td>
                </tr>
              </table>

              <div style="margin-top:16px;padding:12px 16px;background-color:#f1f5f9;border-radius:10px;font-size:13px;color:#475569;">
                <strong>${escapeHtml(customerName || 'Valued Customer')}</strong> &bull; ${tableOrAddress}
                <div style="color:#64748b;font-size:12px;margin-top:2px;">Date: ${new Date(order.placedAt || Date.now()).toLocaleString('en-GB')}</div>
              </div>

              <!-- Items Breakdown -->
              <table role="presentation" width="100%" cellpadding="0" cellspacing="0" style="margin-top:24px;">
                <thead>
                  <tr>
                    <th align="left" style="padding-bottom:8px;border-bottom:2px solid #e2e8f0;color:#64748b;font-size:12px;text-transform:uppercase;">Item</th>
                    <th align="right" style="padding-bottom:8px;border-bottom:2px solid #e2e8f0;color:#64748b;font-size:12px;text-transform:uppercase;">Total</th>
                  </tr>
                </thead>
                <tbody>
                  ${itemsRows}
                </tbody>
              </table>

              <!-- Totals -->
              <table role="presentation" width="100%" cellpadding="0" cellspacing="0" style="margin-top:16px;">
                <tr>
                  <td style="padding:4px 0;color:#64748b;font-size:13px;">Subtotal</td>
                  <td align="right" style="padding:4px 0;color:#334155;font-weight:600;font-size:13px;">${formatNaira(order.subtotal)}</td>
                </tr>
                ${
                  isRemote && order.dispatchFee
                    ? `<tr>
                        <td style="padding:4px 0;color:#64748b;font-size:13px;">Delivery Fee</td>
                        <td align="right" style="padding:4px 0;color:#334155;font-weight:600;font-size:13px;">${formatNaira(order.dispatchFee)}</td>
                      </tr>`
                    : ''
                }
                <tr>
                  <td style="padding:12px 0 6px 0;color:#0f172a;font-size:17px;font-weight:800;border-top:2px solid #0f172a;">Grand Total</td>
                  <td align="right" style="padding:12px 0 6px 0;color:#ea580c;font-size:19px;font-weight:800;border-top:2px solid #0f172a;">${formatNaira(order.total)}</td>
                </tr>
              </table>
            </td>
          </tr>

          <!-- Scannable QR Code Section -->
          <tr>
            <td style="padding:10px 40px 32px 40px;text-align:center;">
              <div style="background-color:#fff7ed;border:2px dashed #fdba74;border-radius:14px;padding:24px;text-align:center;">
                <p style="margin:0 0 12px 0;color:#9a3412;font-size:13px;font-weight:700;text-transform:uppercase;letter-spacing:0.5px;">
                  Official Scannable Verification QR Code
                </p>
                <div style="display:inline-block;padding:12px;background:#ffffff;border-radius:12px;box-shadow:0 2px 6px rgba(0,0,0,0.06);">
                  <img src="cid:order-receipt-qrcode" alt="Receipt QR Code" width="180" height="180" style="display:block;margin:0 auto;border:0;" />
                </div>
                <p style="margin:14px 0 0 0;color:#7c2d12;font-size:12px;line-height:1.5;">
                  Scan this QR code to verify this receipt offline or present it to staff.
                </p>
                ${
                  order.receiptToken
                    ? `<div style="margin-top:6px;font-family:monospace;font-size:11px;color:#9a3412;word-break:break-all;">Token: ${escapeHtml(order.receiptToken.slice(0, 32))}...</div>`
                    : ''
                }
              </div>
            </td>
          </tr>

          <!-- Footer -->
          <tr>
            <td style="padding:20px 40px;background-color:#f8fafc;border-top:1px solid #e2e8f0;text-align:center;">
              <p style="margin:0 0 4px 0;color:#64748b;font-size:12px;">Thank you for dining with ${escapeHtml(restaurantName)}!</p>
              <p style="margin:0;color:#94a0ad;font-size:11px;">&copy; ${currentYear()} Melodian. All rights reserved.</p>
            </td>
          </tr>
        </table>
      </td>
    </tr>
  </table>
</body>
</html>`;

  const text =
    `Official Receipt - ${restaurantName}\n` +
    `Tracker Code: ${order.trackerCode}\n` +
    `Status: ${order.status}\n` +
    `Total: ${formatNaira(order.total)}\n` +
    `Date: ${new Date(order.placedAt || Date.now()).toLocaleString()}\n\n` +
    `Verification Token: ${tokenToEncode}\n` +
    `Thank you for ordering with Melodian!`;

  return {
    subject: `Official Receipt for Order ${order.trackerCode} - ${restaurantName}`,
    text,
    html,
    attachments: [
      {
        filename: `receipt-qr-${order.trackerCode}.png`,
        content: qrBuffer,
        cid: 'order-receipt-qrcode',
      },
    ],
  };
}

// ---- Table QR Code Card Email ------------------------------------------------

/**
 * Builds a printable table QR code card email for restaurant staff / administration.
 */
async function tableQrEmail({ table, restaurant, recipientEmail }) {
  const qrBuffer = await generateQrBuffer(table.qrToken, { width: 400 });

  const html = `<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="UTF-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
  <title>Table QR Card — ${escapeHtml(table.label)}</title>
</head>
<body style="margin:0;padding:0;background-color:#f1f5f9;font-family:-apple-system,BlinkMacSystemFont,'Segoe UI',Roboto,Helvetica,Arial,sans-serif;">
  <table role="presentation" width="100%" cellpadding="0" cellspacing="0" style="background-color:#f1f5f9;">
    <tr>
      <td align="center" style="padding:36px 16px;">
        <table role="presentation" width="520" cellpadding="0" cellspacing="0" style="max-width:520px;width:100%;background-color:#ffffff;border-radius:18px;overflow:hidden;box-shadow:0 6px 18px rgba(0,0,0,0.08);border:1px solid #e2e8f0;">
          
          <!-- Header -->
          <tr>
            <td style="background:linear-gradient(135deg,#ff6b35 0%,#ea580c 100%);background-color:#ff6b35;padding:28px 32px;text-align:center;">
              <h1 style="margin:0;color:#ffffff;font-size:22px;font-weight:800;">🍽️ ${escapeHtml(restaurant.name || 'Melodian Restaurant')}</h1>
              <p style="margin:4px 0 0;color:#ffffff;font-size:13px;opacity:0.92;">Digital Dining Table Card</p>
            </td>
          </tr>

          <!-- Table QR Card Content -->
          <tr>
            <td style="padding:36px 32px;text-align:center;">
              <div style="font-size:12px;color:#64748b;text-transform:uppercase;letter-spacing:1.5px;font-weight:700;">Table Assignment</div>
              <div style="font-size:32px;color:#0f172a;font-weight:800;margin:6px 0 20px 0;">${escapeHtml(table.label)}</div>

              <!-- High-res QR Code -->
              <div style="display:inline-block;padding:16px;background:#ffffff;border:2px solid #fdba74;border-radius:16px;box-shadow:0 4px 12px rgba(255,107,53,0.12);">
                <img src="cid:table-qrcode" alt="Table QR Code" width="240" height="240" style="display:block;margin:0 auto;border:0;" />
              </div>

              <div style="margin-top:24px;background-color:#fff7ed;border-radius:12px;padding:16px 20px;text-align:left;">
                <p style="margin:0 0 6px;color:#9a3412;font-size:13px;font-weight:700;">📌 Instructions for Restaurant Setup:</p>
                <ol style="margin:0;padding-left:20px;color:#7c2d12;font-size:12px;line-height:1.6;">
                  <li>Print this card or place the attached QR code image on <strong>${escapeHtml(table.label)}</strong>.</li>
                  <li>Customers scan this QR code with their camera to immediately open the digital menu and place orders.</li>
                  <li>Orders placed from this scan will automatically link to <strong>${escapeHtml(table.label)}</strong>.</li>
                </ol>
              </div>

              <div style="margin-top:16px;font-family:monospace;font-size:11px;color:#94a0ad;word-break:break-all;">
                Token: ${escapeHtml(table.qrToken)}
              </div>
            </td>
          </tr>

          <!-- Footer -->
          <tr>
            <td style="padding:16px 32px;background-color:#f8fafc;border-top:1px solid #e2e8f0;text-align:center;">
              <p style="margin:0;color:#94a0ad;font-size:11px;">&copy; ${currentYear()} Melodian Management System.</p>
            </td>
          </tr>
        </table>
      </td>
    </tr>
  </table>
</body>
</html>`;

  const text =
    `Table QR Card — ${table.label}\n` +
    `Restaurant: ${restaurant.name}\n` +
    `QR Token: ${table.qrToken}\n\n` +
    `Print the attached QR code image and place it on ${table.label} for customers to scan.`;

  return {
    subject: `Table QR Code Card: ${table.label} — ${restaurant.name}`,
    text,
    html,
    attachments: [
      {
        filename: `table-qr-${table.label.replace(/\s+/g, '_')}.png`,
        content: qrBuffer,
        cid: 'table-qrcode',
      },
    ],
  };
}

// ---- Menu QR Code Email ------------------------------------------------------

/**
 * Builds a menu QR code email for public sharing / promotion.
 */
async function menuQrEmail({ restaurant, recipientEmail }) {
  const qrBuffer = await generateQrBuffer(restaurant.menuQrToken, { width: 400 });

  const html = `<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="UTF-8">
  <title>Menu QR Code — ${escapeHtml(restaurant.name)}</title>
</head>
<body style="margin:0;padding:0;background-color:#f1f5f9;font-family:-apple-system,BlinkMacSystemFont,'Segoe UI',Roboto,Helvetica,Arial,sans-serif;">
  <table role="presentation" width="100%" cellpadding="0" cellspacing="0" style="background-color:#f1f5f9;">
    <tr>
      <td align="center" style="padding:36px 16px;">
        <table role="presentation" width="520" cellpadding="0" cellspacing="0" style="max-width:520px;width:100%;background-color:#ffffff;border-radius:18px;overflow:hidden;box-shadow:0 6px 18px rgba(0,0,0,0.08);border:1px solid #e2e8f0;">
          <tr>
            <td style="background:linear-gradient(135deg,#ff6b35 0%,#ea580c 100%);background-color:#ff6b35;padding:28px 32px;text-align:center;">
              <h1 style="margin:0;color:#ffffff;font-size:22px;font-weight:800;">🍽️ ${escapeHtml(restaurant.name)}</h1>
              <p style="margin:4px 0 0;color:#ffffff;font-size:13px;opacity:0.92;">Digital Menu QR Code</p>
            </td>
          </tr>
          <tr>
            <td style="padding:36px 32px;text-align:center;">
              <h2 style="margin:0 0 16px;color:#0f172a;font-size:20px;font-weight:700;">Scan to View Our Full Menu</h2>
              <div style="display:inline-block;padding:16px;background:#ffffff;border:2px solid #fdba74;border-radius:16px;box-shadow:0 4px 12px rgba(255,107,53,0.12);">
                <img src="cid:menu-qrcode" alt="Menu QR Code" width="240" height="240" style="display:block;margin:0 auto;border:0;" />
              </div>
              <p style="margin:20px 0 0;color:#475569;font-size:14px;line-height:1.5;">
                Scan with any smartphone camera to view items, specials, and place orders.
              </p>
            </td>
          </tr>
          <tr>
            <td style="padding:16px 32px;background-color:#f8fafc;border-top:1px solid #e2e8f0;text-align:center;">
              <p style="margin:0;color:#94a0ad;font-size:11px;">&copy; ${currentYear()} Melodian.</p>
            </td>
          </tr>
        </table>
      </td>
    </tr>
  </table>
</body>
</html>`;

  return {
    subject: `Digital Menu QR Code — ${restaurant.name}`,
    text: `Scan the attached QR code to browse the complete menu at ${restaurant.name}!`,
    html,
    attachments: [
      {
        filename: `menu-qr-${restaurant.name.replace(/\s+/g, '_')}.png`,
        content: qrBuffer,
        cid: 'menu-qrcode',
      },
    ],
  };
}

function escapeHtml(str) {
  return String(str || '')
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;')
    .replace(/'/g, '&#39;');
}

const _year = new Date().getFullYear();
function currentYear() {
  return _year;
}

module.exports = {
  sendEmail,
  generateQrBuffer,
  generateQrDataUrl,
  verificationCodeEmail,
  orderReceiptQrEmail,
  tableQrEmail,
  menuQrEmail,
};
