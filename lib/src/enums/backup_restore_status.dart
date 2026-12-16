/// Enum representing different statuses during a backup process.
enum BackupStatus {
  /// Creating the backup directory when it does not exist.
  creatingBackupDirectory,

  /// Copying the database file.
  writingBackupFile,

  /// Compressing the backup into a `.zip` archive.
  creatingArchive,

  /// The backup finished successfully.
  completed,

  /// The backup failed.
  failed,
}

/// Enum representing different statuses during a restore process.
enum RestoreStatus {
  /// Reading the backup file.
  readingBackupFile,

  /// Extracting the database from a `.zip` archive.
  decodingArchive,

  /// Replacing the database with the backup.
  restoringDatabase,

  /// The restore finished successfully.
  completed,

  /// The restore failed.
  failed,
}
