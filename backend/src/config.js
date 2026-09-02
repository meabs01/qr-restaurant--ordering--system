'use strict';

require('dotenv').config();

function required(name) {
  const v = process.env[name];
  if (!v) throw new Error(`Missing required environment variable: ${name}`);
  return v;
}

function optional(name, fallback) {
  const v = process.env[name];
  return v === undefined || v === '' ? fallback : v;
}

module.exports = {
  nodeEnv: process.env.NODE_ENV || 'development',
  port: parseInt(optional('PORT', '10000'), 10),

  databaseUrl: required('DATABASE_URL'),

  jwt: {
    accessSecret: required('JWT_ACCESS_SECRET'),
    accessTtl: optional('JWT_ACCESS_TTL', '15m'),
    refreshSecret: required('JWT_REFRESH_SECRET'),
    refreshTtl: optional('JWT_REFRESH_TTL', '30d'),
  },

  // Admin bootstrap (locked-in spec: single admin, auto-created on boot if
  // ADMIN_EMAIL and ADMIN_PASSWORD are set and no admin exists yet)
  admin: {
    email: optional('ADMIN_EMAIL', ''),
    password: optional('ADMIN_PASSWORD', ''),
    fullName: optional('ADMIN_FULL_NAME', 'Restaurant Admin'),
  },

  // 6-digit email verification codes
  verification: {
    codeTtl: optional('VERIFICATION_CODE_TTL_HOURS', '24'),
  },

  // SMTP for outbound email (verification codes, password reset)
  smtp: {
    url: optional('SMTP_URL', ''),
    from: optional('SMTP_FROM', 'no-reply@melodian.local'),
  },

  qrTokenSecret: required('QR_TOKEN_SECRET'),

  paystack: {
    secretKey: optional('PAYSTACK_SECRET_KEY', ''),
    publicKey: optional('PAYSTACK_PUBLIC_KEY', ''),
  },

  cors: {
    origins: optional('CORS_ORIGINS', '*').split(',').map((s) => s.trim()),
  },

  supabase: {
    url: optional('SUPABASE_URL', 'https://kkjoidvgcivkgrblcbdv.supabase.co'),
    key: optional('SUPABASE_SERVICE_ROLE_KEY', optional('SUPABASE_KEY', optional('SUPABASE_ANON_KEY', ''))),
    bucket: optional('SUPABASE_STORAGE_BUCKET', 'menu-images'),
  },
};