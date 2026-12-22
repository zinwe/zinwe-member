import 'dart:io';

/// Dio's IO adapter wraps a [SocketException] from opening the connection
/// (DNS, refused, no route) as `connectionError`: nothing was written yet.
/// It also uses `connectionError` for "Connection closed before full header
/// was received" (an [HttpException] after the request went out), which
/// may have landed.
bool failedBeforeSend(Object? error) => error is SocketException;
