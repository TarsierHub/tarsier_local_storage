import 'package:flutter/foundation.dart';

/// The kind of message written by [Logger.log].
enum DebugType {
  /// An error message (red).
  error,

  /// An informational message (blue).
  info,

  /// A warning message (yellow).
  warning,

  /// A success message (green).
  success,

  /// A plain message tagged with a custom label.
  verbose,
}

/// ANSI escape code for green text.
const green = '\x1B[32m';

/// ANSI escape code for red text.
const red = '\x1B[31m';

/// ANSI escape code for blue (cyan) text.
const blue = '\x1B[36m';

/// ANSI escape code for yellow text.
const yellow = '\x1B[33m';

/// ANSI escape code that resets text formatting.
const reset = '\x1B[0m';

/// ANSI escape code for a green background.
const greenBg = '\x1B[48;5;10m';

/// ANSI escape code for a red background.
const redBg = '\x1B[48;5;9m';

/// ANSI escape code for a blue background.
const blueBg = '\x1B[48;5;12m';

/// ANSI escape code for a light blue background.
const lightBlueBg = '\x1B[48;5;117m';

/// ANSI escape code for a yellow background.
const yellowBg = '\x1B[48;5;11m';

/// A small colored console logger that only prints in debug builds.
class Logger {
  static String _formatInBrackets(String text, [int width = 8]) {
    final padding = (width - text.length) ~/ 2;
    final paddedText = text.padLeft(text.length + padding).padRight(width);
    return '[$paddedText]';
  }

  static void _printDebug(Object? object) {
    if (kDebugMode) {
      debugPrint('$object');
    }
  }

  /// Logs [message] with [tag]; [type] selects the color and label.
  static void log(
    String tag,
    String message, {
    DebugType type = DebugType.verbose,
  }) {
    switch (type) {
      case DebugType.info:
        info(message);
      case DebugType.success:
        success(message);
      case DebugType.warning:
        warn(message);
      case DebugType.error:
        error(message);
      case DebugType.verbose:
        _printDebug('$reset${_formatInBrackets(tag)}: $message$reset');
    }
  }

  /// Logs an error message with an optional [stackTrace].
  static void error(String message, [StackTrace? stackTrace]) {
    _printDebug('$red${_formatInBrackets('ERROR')}: $message$reset');
    if (stackTrace != null) {
      _printDebug('$reset$stackTrace$reset');
    }
  }

  /// Logs a warning message.
  static void warn(String message) {
    _printDebug('$yellow${_formatInBrackets('WARNING')}: $message$reset');
  }

  /// Logs an informational message.
  static void info(String message) {
    _printDebug('$blue${_formatInBrackets('INFO')}: $message$reset');
  }

  /// Logs a success message.
  static void success(String message) {
    _printDebug('$green${_formatInBrackets('SUCCESS')}: $message$reset');
  }
}
