import 'package:flutter/material.dart';
import 'package:planeje/backup/usercases/open_file.dart';
import 'package:planeje/utils/message_user.dart';

class BackupController with ChangeNotifier {
  List<BackupItem> backups = [];

  BackupController() {
    _listBackup();
  }

  Future<void> save(String name, GlobalKey<FormState> backupFormKey) async {
    if (!backupFormKey.currentState!.validate()) return;

    try {
      final BackupItem? saved = await OpenFile().backup(name);

      if (saved == null) return;

      await _listBackup();

      _messageUser();
    } catch (e) {
      MessageUser.error('Erro ao realizar backup: $e');
    }
  }

  Future<void> _listBackup() async {
    backups = await OpenFile().getBackup();

    notifyListeners();
  }

  void _messageUser() => MessageUser.success('Backup realizado com sucesso.');

  Future<void> deletFile(BackupItem backup) async {
    await OpenFile().deleteFile(backup);
    await _listBackup();
  }

  Future<void> shareFile(BackupItem backup) async {
    try {
      await OpenFile().shareFile(backup);
    } catch (e) {
      MessageUser.error('Erro ao compartilhar backup: $e');
    }
  }
}
