'use strict';

const jwt = require('jsonwebtoken');

const config = require('../config');
const { HttpError } = require('../errors');

function signAccessToken(user) {
  return jwt.sign(
    { sub: user.id, role: user.role, email: user.email },
    config.jwt.accessSecret,
    { expiresIn: config.jwt.accessTtl },
  );
}

function verifyAccessToken(token) {
  try {
    return jwt.verify(token, config.jwt.accessSecret);
  } catch (_err) {
    throw new HttpError(401, 'invalid_token', 'Access token is invalid or expired.');
  }
}

/**
 * Express middleware: require a valid Bearer access token. Attaches the
 * decoded claims to `req.auth`. Roles that the user must NOT be are added
 * in route handlers via `requireRole(...allowed)`.
 */
function requireAuth(req, _res, next) {
  const header = req.get('authorization') || '';
  const [scheme, token] = header.split(' ');
  if (scheme !== 'Bearer' || !token) {
    return next(new HttpError(401, 'missing_token', 'Authorization header missing.'));
  }
  try {
    req.auth = verifyAccessToken(token);
    return next();
  } catch (err) {
    return next(err);
  }
}

function requireRole(...allowed) {
  return function (req, _res, next) {
    if (!req.auth) {
      return next(new HttpError(401, 'missing_token', 'Not authenticated.'));
    }
    if (!allowed.includes(req.auth.role)) {
      return next(new HttpError(403, 'forbidden', 'Insufficient permissions.'));
    }
    return next();
  };
}

module.exports = { signAccessToken, verifyAccessToken, requireAuth, requireRole };