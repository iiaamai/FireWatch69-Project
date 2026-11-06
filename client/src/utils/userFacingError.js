const SAFE_SERVER_MESSAGES = {
  'Invalid email or password': 'Unable to sign in. Check email and password.',
  'Account is not active': 'Account is waiting for activation.',
  'Validation failed': 'Check your entries and try again.',
  'Resource already exists': 'An account or record with that information already exists.',
};

const NETWORK_RE = /failed to fetch|networkerror|socketexception|failed host lookup|enotfound|econnrefused|no address associated|clientexception/i;

export function isNetworkFailure(err) {
  if (!err) return false;
  if (err.isNetwork) return true;
  const name = err.name || '';
  const msg = String(err.message || err);
  if (name === 'TypeError' && NETWORK_RE.test(msg)) return true;
  return NETWORK_RE.test(msg);
}

export function isTimeoutFailure(err) {
  if (!err) return false;
  if (err.name === 'AbortError') return true;
  return /timed out|timeout/i.test(String(err.message || ''));
}

export function mapUserFacingMessage({ status, serverMessage, cause, context = 'default' } = {}) {
  if (isNetworkFailure(cause) || isNetworkFailure({ message: serverMessage })) {
    return 'No internet connection.';
  }
  if (isTimeoutFailure(cause) || /timed out/i.test(String(serverMessage || ''))) {
    return 'Request timed out. Try again.';
  }

  const allowlisted = SAFE_SERVER_MESSAGES[serverMessage];

  if (context === 'login') {
    if (status === 403 || allowlisted === 'Account is waiting for activation.') {
      return 'Account is waiting for activation.';
    }
    return 'Unable to sign in. Check email and password.';
  }

  if (allowlisted) return allowlisted;
  if (status === 400) return 'Check your entries and try again.';
  if (status === 401) return 'Your session expired. Sign in again.';
  if (status === 403) return "You don't have permission for this action.";
  if (status === 404) return 'That record was not found.';
  if (status === 409) return 'An account or record with that information already exists.';
  if (status >= 500) return 'Something went wrong. Please try again.';
  return 'Something went wrong. Please try again.';
}

export function userFacingError({ status, serverMessage, cause } = {}, { context = 'default' } = {}) {
  const err = new Error(mapUserFacingMessage({ status, serverMessage, cause, context }));
  err.status = status;
  err.isUserFacing = true;
  err.isNetwork = isNetworkFailure(cause);
  if (cause?.details) err.details = cause.details;
  return err;
}

export function toUserFacingMessage(err, { context = 'default' } = {}) {
  if (!err) return 'Something went wrong. Please try again.';
  if (err.isUserFacing && context === 'default') return err.message;
  return mapUserFacingMessage({
    status: err.status,
    serverMessage: err.rawMessage,
    cause: err,
    context,
  });
}
