'use strict';

const crypto = require('crypto');

const config = require('../config');

/**
 * Generates an opaque, signed QR token. The token itself is a random 32-byte
 * string (base64url) signed with HMAC-SHA256 using QR_TOKEN_SECRET so the
 * server can detect tampering before the DB lookup.
 *
 * Stored in `qr_tokens.token` column; the signed value is what the QR code
 * encodes. The consume path validates the signature, then performs an atomic
 * UPDATE...WHERE used=false...RETURNING to flip `used` (build plan §2 items
 * 2 and 3 — idempotent, no SELECT-then-UPDATE gap).
 */
function generateSignedToken() {
  const payload = crypto.randomBytes(32).toString('base64url');
  const sig = crypto
    .createHmac('sha256', config.qrTokenSecret)
    .update(payload)
    .digest('base64url')
    .slice(0, 22); // truncate to 22 chars; ~128 bits of security
  return `${payload}.${sig}`;
}

function verifySignedToken(token) {
  if (typeof token !== 'string' || !token.includes('.')) return null;
  const [payload, sig] = token.split('.');
  if (!payload || !sig) return null;
  const expected = crypto
    .createHmac('sha256', config.qrTokenSecret)
    .update(payload)
    .digest('base64url')
    .slice(0, 22);
  // constant-time compare
  const a = Buffer.from(sig);
  const b = Buffer.from(expected);
  if (a.length !== b.length) return null;
  return crypto.timingSafeEqual(a, b) ? payload : null;
}

function generateMenuQrToken() {
  return `menu-${crypto.randomBytes(24).toString('base64url')}`;
}

function generateTableQrToken() {
  // Tables are public by design — anyone with this string can browse the
  // menu. The token is signed in the DB row so it can be soft-revoked, but
  // it does not need an HMAC for that to work (the lookup is by indexed col).
  return `tbl-${crypto.randomBytes(18).toString('base64url')}`;
}

module.exports = {
  generateSignedToken,
  verifySignedToken,
  generateMenuQrToken,
  generateTableQrToken,
};