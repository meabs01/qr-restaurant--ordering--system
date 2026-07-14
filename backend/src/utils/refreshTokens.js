'use strict';

const crypto = require('crypto');

const config = require('../config');

function hashRefreshToken(token) {
  return crypto.createHash('sha256').update(token).digest('hex');
}

function generateRefreshToken() {
  return crypto.randomBytes(48).toString('base64url');
}

function refreshTokenExpiry() {
  const ms = parseDuration(config.jwt.refreshTtl);
  return new Date(Date.now() + ms);
}

function parseDuration(spec) {
  // Very small parser for strings like "30d", "15m", "1h"
  const m = /^(\d+)([smhd])$/.exec(spec);
  if (!m) return 30 * 24 * 60 * 60 * 1000; // 30 days
  const n = parseInt(m[1], 10);
  const unit = m[2];
  const factor = { s: 1e3, m: 60e3, h: 3600e3, d: 86400e3 }[unit];
  return n * factor;
}

module.exports = { hashRefreshToken, generateRefreshToken, refreshTokenExpiry };