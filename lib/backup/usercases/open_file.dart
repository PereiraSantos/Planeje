import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:planeje/database/app_database.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

class BackupItem {
  const BackupItem({required this.name, required this.path});

  final String name;
  final String path;

  bool get isContentUri => path.startsWith('content://');

  Map<String, dynamic> toJson() => {'name': name, 'path': path};

  factory BackupItem.fromJson(Map<String, dynamic> json) => BackupItem(
    name: json['name'] as String? ?? '',
    path: json['path'] as String? ?? '',
  );
}

class OpenFile {
  static const MethodChannel _channel = MethodChannel('com.br.planeje/backup');
  static const String _historyKey = 'backup_history';

  Future<Directory> _pathSaveDatabase() async {
    final Directory tempDir = await getTemporaryDirectory();
    return tempDir;
  }

  Future<String> _databaseFilePath() async {
    return await getDatabaseFilePath();
  }

  Future<void> _checkpointDatabase() async {
    try {
      final AppDatabase db = await getInstance();
      await db.database.rawQuery('PRAGMA wal_checkpoint(TRUNCATE)');
    } catch (_) {
      // Ignora caso o banco não esteja em modo WAL.
    }
  }

  Future<BackupItem?> backup(String name) async {
    final String trimmed = name.trim();
    final String fileName = trimmed.endsWith('.db') ? trimmed : '$trimmed.db';

    await _checkpointDatabase();
    final String dbPath = await _databaseFilePath();

    if (Platform.isAndroid || Platform.isLinux) {
      final Map<String, dynamic>? result = await _channel.invokeMapMethod<String, dynamic>(
        'saveBackup',
        {'fileName': fileName, 'sourcePath': dbPath},
      );

      if (result == null) return null;

      final BackupItem item = BackupItem(
        name: result['name']?.toString() ?? fileName,
        path: result['uri']?.toString() ?? '',
      );

      await _addToHistory(item);
      return item;
    }

    final File file = File(dbPath);
    final Uint8List bytes = await file.readAsBytes();

    final Directory directory = await _pathSaveDatabase();
    final File fileBackup = File('${directory.path}/$fileName');

    await fileBackup.writeAsBytes(bytes);

    return BackupItem(name: fileName, path: fileBackup.path);
  }

  Future<List<BackupItem>> getBackup() async {
    final List<BackupItem> history = await _loadHistory();
    final Set<String> seenPaths = history.map((item) => item.path).toSet();

    final Directory tempDir = await _pathSaveDatabase();
    if (await tempDir.exists()) {
      for (final FileSystemEntity entity in tempDir.listSync()) {
        if (entity is File && entity.path.endsWith('.db') && !seenPaths.contains(entity.path)) {
          history.add(BackupItem(name: Uri.file(entity.path).pathSegments.last, path: entity.path));
        }
      }
    }

    return history;
  }

  Future<bool> deleteFile(BackupItem item) async {
    if (item.isContentUri && Platform.isAndroid) {
      await _channel.invokeMethod<bool>('deleteBackup', {'uri': item.path});
    } else {
      final File file = File(item.path);
      if (await file.exists()) await file.delete();
    }

    await _removeFromHistory(item.path);
    return true;
  }

  Future<void> shareFile(BackupItem item) async {
    if (item.isContentUri && Platform.isAndroid) {
      await _channel.invokeMethod('shareBackup', {'uri': item.path});
      return;
    }

    final XFile file = XFile(item.path);
    final ShareParams params = ShareParams(files: [file]);
    await SharePlus.instance.share(params);
  }

  Future<List<BackupItem>> _loadHistory() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final List<String> rawList = prefs.getStringList(_historyKey) ?? [];

    return rawList
        .map((entry) {
          try {
            return BackupItem.fromJson(jsonDecode(entry) as Map<String, dynamic>);
          } catch (_) {
            return null;
          }
        })
        .whereType<BackupItem>()
        .where((item) => item.path.isNotEmpty)
        .toList();
  }

  Future<void> _addToHistory(BackupItem item) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final List<BackupItem> current = await _loadHistory();
    current.removeWhere((existing) => existing.path == item.path);
    current.insert(0, item);
    await prefs.setStringList(_historyKey, current.map((e) => jsonEncode(e.toJson())).toList());
  }

  Future<void> _removeFromHistory(String path) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final List<BackupItem> current = await _loadHistory();
    current.removeWhere((existing) => existing.path == path);
    await prefs.setStringList(_historyKey, current.map((e) => jsonEncode(e.toJson())).toList());
  }
}
