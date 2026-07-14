'use strict';

const express = require('express');
const helmet = require('helmet');
const cors = require('cors');
const morgan = require('morgan');

const config = require('./config');
const errorMiddleware = require('./middleware/error');
const authRoutes = require('./routes/auth');
const adminRoutes = require('./routes/admin');
const restaurantRoutes = require('./routes/restaurant');
const menuRoutes = require('./routes/menu');
const tablesRoutes = require('./routes/tables');
const waitersRoutes = require('./routes/waiters');
const ordersRoutes = require('./routes/orders');

function createApp() {
  const app = express();

  app.use(helmet());
  app.use(
    cors({
      origin:
        config.cors.origins.length === 1 && config.cors.origins[0] === '*'
          ? true
          : config.cors.origins,
      credentials: true,
    }),
  );
  app.use(express.json({ limit: '1mb' }));
  if (config.nodeEnv !== 'test') {
    app.use(morgan(config.nodeEnv === 'production' ? 'combined' : 'dev'));
  }

  app.get('/health', (_req, res) => res.json({ ok: true }));

  app.use('/api/auth', authRoutes);
  app.use('/api/admin', adminRoutes);
  app.use('/api/restaurant', restaurantRoutes);
  app.use('/api/menu', menuRoutes);
  app.use('/api/tables', tablesRoutes);
  app.use('/api/waiters', waitersRoutes);
  app.use('/api/orders', ordersRoutes);

  app.use((_req, res) => res.status(404).json({ error: 'not_found' }));
  app.use(errorMiddleware);

  return app;
}

module.exports = { createApp };