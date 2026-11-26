import 'dart:io';

/// Returns true when [error] is a native [SocketException].
bool isSocketException(Object error) => error is SocketException;
