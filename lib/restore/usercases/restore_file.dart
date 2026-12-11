import 'dart:io';

import 'package:flutter/services.dart';
import 'package:planeje/backup/usercases/open_file.dart';
import 'package:planeje/database/app_database.dart';

class RestoreFile {
  static const MethodChannel _channel = MethodChannel('com.br.planeje/backup');

  Future<String> _databaseFilePath() async {
    return await getDatabaseFilePath();
  }

  Future<void> _closeDatabase() async {
    try {
      final AppDatabase db = await getInstance();
      await db.close();
    } catch (_) {
      // Ignora caso o banco ainda não esteja aberto.
    }
  }

  Future<BackupItem?> pickBackupFile() async {
    if (!Platform.isAndroid && !Platform.isLinux) {
      throw UnsupportedError('Seleção de backup disponível apenas no Android e Linux.');
    }

    final Map<String, dynamic>? result = await _channel.invokeMapMethod<String, dynamic>('pickBackup');

    if (result == null) return null;

    return BackupItem(
      name: result['name']?.toString() ?? 'backup.db',
      path: result['uri']?.toString() ?? '',
    );
  }

  Future<bool> restore(BackupItem backup) async {
    final String targetPath = await _databaseFilePath();

    await _closeDatabase();

    if ((Platform.isAndroid && backup.isContentUri) || Platform.isLinux) {
      final bool? restored = await _channel.invokeMethod<bool>(
        'restoreBackup',
        {'uri': backup.path, 'targetPath': targetPath},
      );

      if (restored != true) return false;
    } else {
      final File sourceFile = File(backup.path);
      if (!await sourceFile.exists()) {
        throw Exception('Arquivo de backup não encontrado.');
      }

      for (final suffix in ['-wal', '-shm', '-journal']) {
        final File sidecar = File('$targetPath$suffix');
        if (await sidecar.exists()) await sidecar.delete();
      }

      await sourceFile.copy(targetPath);
    }

    await migrationDatabase();
    return true;
  }
}
