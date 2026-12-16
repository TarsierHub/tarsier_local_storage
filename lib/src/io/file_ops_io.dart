import 'dart:io';
import 'dart:typed_data';

/// Whether a file exists at [path].
Future<bool> fileExists(String path) => File(path).exists();

/// Reads all bytes of the file at [path].
Future<Uint8List> readFileBytes(String path) => File(path).readAsBytes();

/// Creates the directory at [path] (and its parents) if it does not exist.
Future<void> ensureDirectory(String path) async {
  await Directory(path).create(recursive: true);
}

/// Writes [bytes] to [path], replacing any existing file.
Future<void> writeFileBytes(String path, List<int> bytes) async {
  await File(path).writeAsBytes(bytes, flush: true);
}

/// Replaces the SQLite file at [databasePath] with [bytes].
///
/// The bytes are written to a temporary file first so a failed write never
/// leaves a half-written database behind. Stale `-wal`, `-shm` and `-journal`
/// files are removed, since replaying them over the restored file would corrupt
/// it. The database must be closed before calling this.
Future<void> replaceDatabaseFile(String databasePath, List<int> bytes) async {
  final target = File(databasePath);
  final temp = File('$databasePath.restore');
  await target.parent.create(recursive: true);
  await temp.writeAsBytes(bytes, flush: true);

  for (final suffix in const ['-wal', '-shm', '-journal']) {
    final sidecar = File('$databasePath$suffix');
    if (await sidecar.exists()) await sidecar.delete();
  }
  if (await target.exists()) await target.delete();
  await temp.rename(databasePath);
}
