enum UserFacingContext { login, general }

const _safeServerMessages = {
  'Invalid email or password': 'Unable to sign in. Check email and password.',
  'Account is not active': 'Account is waiting for activation.',
  'Validation failed': 'Check your entries and try again.',
  'The SOS pin is outside the FireWatch reporting area.':
      'The SOS pin is outside the FireWatch reporting area.',
  'Resource already exists': 'An account or record with that information already exists.',
};

bool isNetworkFailure(Object? error) {
  if (error == null) return false;
  final text = error.toString().toLowerCase();
  return text.contains('socketexception') ||
      text.contains('clientexception') ||
      text.contains('failed host lookup') ||
      text.contains('no address associated') ||
      text.contains('network is unreachable') ||
      text.contains('connection refused') ||
      text.contains('failed to fetch');
}

int? _statusOf(Object? error) {
  if (error == null) return null;
  try {
    final dynamic value = error;
    final code = value.statusCode;
    if (code is int) return code;
  } catch (_) {}
  return null;
}

String? _messageOf(Object? error) {
  if (error == null) return null;
  try {
    final dynamic value = error;
    final message = value.message;
    if (message is String) return message;
  } catch (_) {}
  return null;
}

String userFacingMessage({
  Object? error,
  int? statusCode,
  String? serverMessage,
  UserFacingContext context = UserFacingContext.general,
}) {
  if (isNetworkFailure(error) || isNetworkFailure(serverMessage)) {
    return 'No internet connection.';
  }
  final text = error?.toString() ?? '';
  if (text.toLowerCase().contains('timed out') || text.toLowerCase().contains('timeout')) {
    return 'Request timed out. Try again.';
  }

  final status = statusCode ?? _statusOf(error);
  final server = serverMessage ?? _messageOf(error);
  final allowlisted = server == null ? null : _safeServerMessages[server];

  if (context == UserFacingContext.login) {
    if (status == 0 || text == 'No internet connection.') {
      return 'Unable to reach the FireWatch server. Check your connection and try again.';
    }
    if (status != null && status >= 500) {
      return 'The FireWatch server is unavailable. Please try again shortly.';
    }
    if (status == 403 || allowlisted == 'Account is waiting for activation.') {
      return 'Account is waiting for activation.';
    }
    if (text.contains('responder accounts only')) {
      return 'This app is for responder accounts only.';
    }
    return 'Unable to sign in. Check email and password.';
  }

  if (allowlisted != null) return allowlisted;
  if (status == 400) return 'Check your entries and try again.';
  if (status == 401) return 'Your session expired. Sign in again.';
  if (status == 403) return "You don't have permission for this action.";
  if (status == 404) return 'That record was not found.';
  if (status == 409) return 'An account or record with that information already exists.';
  if (status != null && status >= 500) return 'Something went wrong. Please try again.';
  return 'Something went wrong. Please try again.';
}
