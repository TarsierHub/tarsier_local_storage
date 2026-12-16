// File-system helpers used by backup/restore. Implemented with `dart:io` on
// native platforms; the web variant throws [UnsupportedError].
export 'file_ops_web.dart' if (dart.library.io) 'file_ops_io.dart';
