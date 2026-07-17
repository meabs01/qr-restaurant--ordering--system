'use strict';

const { getHub } = require('../realtime');

/**
 * Publish an order update over WebSocket. Fire-and-forget — failures here
 * should not block the HTTP response.
 */
function publishOrder(orderId) {
  const hub = getHub();
  if (!hub) return;
  hub.publishOrder(orderId).catch(() => {});
}

module.exports = { publishOrder };