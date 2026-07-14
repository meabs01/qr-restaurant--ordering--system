'use strict';

const { HttpError } = require('../errors');

function errorMiddleware(err, _req, res, _next) {
  if (err instanceof HttpError) {
    return res
      .status(err.status)
      .json({ error: err.code, message: err.message, details: err.details });
  }
  if (err && err.name === 'ZodError') {
    return res.status(400).json({
      error: 'validation_failed',
      message: 'Request body failed validation.',
      details: err.errors,
    });
  }
  // eslint-disable-next-line no-console
  console.error('[unhandled]', err);
  return res
    .status(500)
    .json({ error: 'internal_error', message: 'Something went wrong.' });
}

module.exports = errorMiddleware;