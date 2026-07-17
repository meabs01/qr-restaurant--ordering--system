'use strict';

const { WebSocketServer } = require('ws');
const jwt = require('jsonwebtoken');
const config = require('./config');
const prisma = require('./prisma');

/**
 * Realtime order-status push. Clients connect to `/ws?token=<JWT>` and send
 * `{type: 'subscribe', orderId}` to start receiving `{type: 'order', ...}`
 * frames whenever that order's status changes. Triggers come from the same
 * places that update `orders.status` (status transitions, atomic consume).
 *
 * Simple in-process pub/sub — fine for a single-node Render deployment. A
 * multi-node deploy would back this with Redis pub/sub.
 */

function verifyToken(token) {
  try {
    return jwt.verify(token, config.jwt.accessSecret);
  } catch (_) {
    return null;
  }
}

class RealtimeHub {
  constructor(server) {
    this.wss = new WebSocketServer({ server, path: '/ws' });
    this.wss.on('connection', this._onConnection.bind(this));
    this.subs = new Map(); // orderId -> Set<ws>
  }

  _onConnection(ws, req) {
    const url = new URL(req.url, 'http://localhost');
    const token = url.searchParams.get('token');
    const claims = token ? verifyToken(token) : null;
    if (!claims) {
      ws.close(4401, 'unauthorized');
      return;
    }
    ws.userId = claims.sub;
    ws.role = claims.role;
    ws.subscribed = new Set();

    ws.on('message', (raw) => {
      let msg;
      try { msg = JSON.parse(raw); } catch (_) { return; }
      if (msg?.type === 'subscribe' && typeof msg.orderId === 'string') {
        ws.subscribed.add(msg.orderId);
        if (!this.subs.has(msg.orderId)) this.subs.set(msg.orderId, new Set());
        this.subs.get(msg.orderId).add(ws);
        ws.send(JSON.stringify({ type: 'subscribed', orderId: msg.orderId }));
      } else if (msg?.type === 'unsubscribe' && typeof msg.orderId === 'string') {
        ws.subscribed.delete(msg.orderId);
        this.subs.get(msg.orderId)?.delete(ws);
      }
    });

    ws.on('close', () => {
      for (const orderId of ws.subscribed) {
        this.subs.get(orderId)?.delete(ws);
      }
    });
  }

  /**
   * Notify all subscribers of an order. `payload` is the full row snapshot
   * the API would return (status + statusHistory). We re-fetch here so the
   * frame is consistent.
   */
  async publishOrder(orderId) {
    const order = await prisma.order.findUnique({
      where: { id: orderId },
      include: {
        items: true,
        table: true,
        waiter: true,
        dispatcher: true,
      },
    });
    if (!order) return;
    const events = await prisma.orderStatusEvent.findMany({
      where: { orderId },
      orderBy: { createdAt: 'asc' },
    });
    const payload = {
      id: order.id,
      orderType: order.orderType,
      status: order.status,
      trackerCode: order.trackerCode,
      tableLabel: order.table?.label ?? null,
      total: Number(order.total),
      dispatchFee: order.dispatchFee === null ? null : Number(order.dispatchFee),
      deliveryAddress: order.deliveryAddress,
      updatedAt: order.updatedAt,
      statusHistory: events.map((e) => ({
        fromStatus: e.fromStatus,
        toStatus: e.toStatus,
        actorRole: e.actorRole,
        createdAt: e.createdAt,
      })),
    };
    const message = JSON.stringify({ type: 'order', order: payload });
    for (const ws of this.subs.get(orderId) || []) {
      try {
        if (ws.readyState === 1) ws.send(message);
      } catch (_) { /* ignore */ }
    }
  }
}

let hub = null;
function attach(server) {
  if (hub) return hub;
  hub = new RealtimeHub(server);
  return hub;
}
function getHub() {
  return hub;
}

module.exports = { attach, getHub };