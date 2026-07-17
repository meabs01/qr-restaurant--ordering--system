'use strict';

const config = require('../config');

const PAYSTACK_BASE = 'https://api.paystack.co';

async function paystackFetch(path, init = {}) {
  const res = await fetch(`${PAYSTACK_BASE}${path}`, {
    ...init,
    headers: {
      authorization: `Bearer ${config.paystack.secretKey}`,
      'content-type': 'application/json',
      accept: 'application/json',
      ...(init.headers || {}),
    },
  });
  const text = await res.text();
  let json = null;
  try { json = text ? JSON.parse(text) : null; } catch (_) { /* not JSON */ }
  if (!res.ok) {
    const msg = json?.message || `Paystack ${path} failed (HTTP ${res.status})`;
    const err = new Error(msg);
    err.status = res.status;
    err.paystackResponse = json;
    throw err;
  }
  return json;
}

/**
 * Initialise a Paystack transaction. Returns the `authorization_url` and the
 * `reference` the app must round-trip back to `/verify`.
 *
 * If `PAYSTACK_SECRET_KEY` is not set we fall back to a mock — handy for
 * development / school-project demos where no live keys are wired up. The
 * mock flow is clearly labelled in the response.
 */
async function initializeTransaction({ email, amountKobo, currency = 'NGN', reference, callbackUrl }) {
  if (!config.paystack.secretKey) {
    return {
      reference: reference || `MOCK-${Date.now()}`,
      authorization_url: callbackUrl || 'https://example.com/mock-pay-return',
      isMock: true,
    };
  }
  const res = await paystackFetch('/transaction/initialize', {
    method: 'POST',
    body: JSON.stringify({
      email,
      amount: amountKobo,
      currency,
      reference,
      callback_url: callbackUrl,
    }),
  });
  return {
    reference: res.data.reference,
    authorization_url: res.data.authorization_url,
    isMock: false,
  };
}

/**
 * Server-side verify. The locked-in spec is explicit: order status only moves
 * to `payment_confirmed` after this call returns `status === 'success'`. The
 * Flutter app cannot fake a success — only Paystack can.
 *
 * In mock mode (no secret key) we accept any reference that starts with `MOCK-`.
 */
async function verifyTransaction(reference) {
  if (!config.paystack.secretKey) {
    if (typeof reference !== 'string' || !reference.startsWith('MOCK-')) {
      const err = new Error('Mock mode: only MOCK-* references are accepted.');
      err.status = 400;
      throw err;
    }
    return {
      status: 'success',
      reference,
      amount: null,
      currency: 'NGN',
      paidAt: new Date().toISOString(),
      isMock: true,
    };
  }
  const res = await paystackFetch(`/transaction/verify/${encodeURIComponent(reference)}`);
  return {
    status: res.data.status, // 'success' | 'failed' | 'abandoned' | ...
    reference: res.data.reference,
    amount: res.data.amount, // kobo
    currency: res.data.currency,
    paidAt: res.data.paid_at,
    channel: res.data.channel,
    isMock: false,
  };
}

module.exports = { initializeTransaction, verifyTransaction };