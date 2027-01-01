import { verifyAccessToken } from '../utils/token.js';
import { User } from '../models/User.js';
import { ACCOUNT_STATUS } from '../constants/roles.js';
import { isIncidentOfficial, isRegisteredResident, isResponder } from '../constants/mobileAccess.js';

export function initSockets(io) {
  io.use(async (socket, next) => {
    try {
      const token = socket.handshake.auth?.token;
      if (!token) throw new Error('Authentication required');
      const payload = verifyAccessToken(token);
      const user = await User.findById(payload.sub);
      if (!user || user.accountStatus !== ACCOUNT_STATUS.ACTIVE) {
        throw new Error('Account is not active');
      }
      socket.data.user = user;
      socket.data.expiresAt = payload.exp * 1000;
      next();
    } catch {
      next(new Error('Invalid or expired session'));
    }
  });

  io.on('connection', (socket) => {
    const expiry = setTimeout(() => socket.disconnect(true), Math.max(0, socket.data.expiresAt - Date.now()));
    socket.once('disconnect', () => clearTimeout(expiry));
    socket.join('account:' + socket.data.user._id.toString());
    if (isIncidentOfficial(socket.data.user.role)) socket.join('officials');
    if (isResponder(socket.data.user.role)) socket.join('responder:' + socket.data.user._id.toString());
    if (isRegisteredResident(socket.data.user.role)) {
      socket.join('resident:' + socket.data.user._id.toString());
    }
  });
}
