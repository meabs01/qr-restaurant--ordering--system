'use strict';

const crypto = require('crypto');
const config = require('./config');

/**
 * Generate an HMAC-signed receipt token. Format: `<base64url-payload>.<sig>`
 * Where the payload is `{orderId, totalKobo, currency, issuedAt}` so anyone
 * holding the token (or the QR it encodes) can verify it offline with the
 * backend's `verifyReceipt` helper. The token is what the QR codes on the
 * receipt encode, and what `GET /api/orders/:id/receipt` returns.
 */
function generateReceiptToken({ orderId, totalKobo, currency, issuedAt }) {
  const payload = {
    orderId,
    totalKobo: Math.round(totalKobo),
    currency,
    issuedAt,
  };
  const payloadB64 = Buffer.from(JSON.stringify(payload)).toString('base64url');
  const sig = crypto
    .createHmac('sha256', config.qrTokenSecret)
    .update(payloadB64)
    .digest('base64url')
    .slice(0, 22);
  return `${payloadB64}.${sig}`;
}

function verifyReceiptToken(token) {
  if (typeof token !== 'string' || !token.includes('.')) return null;
  const [payloadB64, sig] = token.split('.');
  if (!payloadB64 || !sig) return null;
  const expected = crypto
    .createHmac('sha256', config.qrTokenSecret)
    .update(payloadB64)
    .digest('base64url')
    .slice(0, 22);
  const a = Buffer.from(sig);
  const b = Buffer.from(expected);
  if (a.length !== b.length) return null;
  if (!crypto.timingSafeEqual(a, b)) return null;
  try {
    return JSON.parse(Buffer.from(payloadB64, 'base64url').toString('utf8'));
  } catch (_) {
    return null;
  }
}

module.exports = { generateReceiptToken, verifyReceiptToken };