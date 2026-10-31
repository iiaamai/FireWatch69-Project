import { verifyAccessToken } from '../utils/token.js';
import { User } from '../models/User.js';
import { ACCOUNT_STATUS } from '../constants/roles.js';

/** Attach req.user when Bearer token is valid; otherwise leave req.user undefined. */
export async function optionalAuth(req, res, next) {
  try {
    const header = req.headers.authorization || '';
    const [scheme, token] = header.split(' ');
    if (scheme !== 'Bearer' || !token) {
      return next();
    }
    let payload;
    try {
      payload = verifyAccessToken(token);
    } catch {
      return next();
    }
    const user = await User.findById(payload.sub);
    if (user && user.accountStatus === ACCOUNT_STATUS.ACTIVE) {
      req.user = user;
    }
    return next();
  } catch (err) {
    return next(err);
  }
}
