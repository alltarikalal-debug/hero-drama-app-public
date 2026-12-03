import 'dart:async';
import 'dart:io';

import '../services/api/api_exception.dart';

/// Why a request failed, in the terms a viewer understands.
enum NetErrorKind {
  /// No usable connection: the phone is offline, or the host cannot be reached.
  offline,

  /// Connected, but the request timed out or is taking far too long.
  slow,

  /// The server answered with an error (5xx, or a failure envelope).
  server,

  /// Anything we could not classify. Treated like a server problem in the UI.
  unknown,
}

/// Classifies an error thrown by the API layer so the UI can say something
/// true instead of showing an empty screen.
///
/// The API client tags its own failures with a code (`OFFLINE`, `TIMEOUT`,
/// `SERVER`) in `api_client.dart`; raw socket and timeout errors are also
/// handled in case something throws them directly.
NetErrorKind classifyNetError(Object? error) {
  if (error is ApiException) {
    switch (error.code) {
      case 'OFFLINE':
      case 'NO_CONNECTION':
        return NetErrorKind.offline;
      case 'TIMEOUT':
        return NetErrorKind.slow;
      case 'SERVER':
        return NetErrorKind.server;
    }
    final status = error.statusCode;
    if (status != null && status >= 500) return NetErrorKind.server;
    return NetErrorKind.unknown;
  }
  if (error is SocketException) return NetErrorKind.offline;
  if (error is TimeoutException) return NetErrorKind.slow;
  if (error is HandshakeException) return NetErrorKind.offline;
  return NetErrorKind.unknown;
}
