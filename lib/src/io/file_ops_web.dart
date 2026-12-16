import 'dart:typed_data';

const _message = 'File based backup/restore is not supported on the web.';

/// Not supported on the web.
Future<bool> fileExists(String path) => throw UnsupportedError(_message);

/// Not supported on the web.
Future<Uint8List> readFileBytes(String path) =>
    throw UnsupportedError(_message);

/// Not supported on the web.
Future<void> ensureDirectory(String path) => throw UnsupportedError(_message);

/// Not supported on the web.
Future<void> writeFileBytes(String path, List<int> bytes) =>
    throw UnsupportedError(_message);

/// Not supported on the web.
Future<void> replaceDatabaseFile(String databasePath, List<int> bytes) =>
    throw UnsupportedError(_message);
