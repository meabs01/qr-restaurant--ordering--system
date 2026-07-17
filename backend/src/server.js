'use strict';

const http = require('http');
const config = require('./config');
const { createApp } = require('./app');
const { ensureAdminExists } = require('./services/adminBootstrap');
const { attach: attachRealtime } = require('./realtime');

(async function start() {
  try {
    const result = await ensureAdminExists();
    if (result.created) {
      // eslint-disable-next-line no-console
      console.log(`[server] admin auto-created from env (id=${result.adminId})`);
    } else if (result.reason !== 'admin_env_not_set') {
      // eslint-disable-next-line no-console
      console.log(`[server] admin bootstrap: ${result.reason}`);
    }
  } catch (err) {
    // eslint-disable-next-line no-console
    console.error('[server] admin bootstrap failed:', err);
  }

  const app = createApp();
  const server = http.createServer(app);
  attachRealtime(server);

  server.listen(config.port, () => {
    // eslint-disable-next-line no-console
    console.log(`melodian-backend listening on :${config.port} (${config.nodeEnv})`);
  });
})();