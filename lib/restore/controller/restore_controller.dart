import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:planeje/backup/usercases/open_file.dart';
import 'package:planeje/restore/usercases/restore_file.dart';
import 'package:planeje/utils/message_user.dart';

class RestoreController with ChangeNotifier {
  BackupItem? selectedBackup;
  bool isRestoring = false;

  Future<void> pickFile(TextEditingController fileNameController) async {
    try {
      final BackupItem? picked = await RestoreFile().pickBackupFile();

      if (picked == null) return;

      selectedBackup = picked;
      fileNameController.text = picked.name;
      notifyListeners();
    } on PlatformException catch (e) {
      MessageUser.error(e.message ?? 'Erro ao selecionar arquivo de backup.');
    } catch (e) {
      MessageUser.error('Erro ao selecionar arquivo de backup: $e');
    }
  }

  Future<bool> restore(GlobalKey<FormState> restoreFormKey) async {
    if (!restoreFormKey.currentState!.validate()) return false;
    if (selectedBackup == null) {
      MessageUser.error('Selecione um arquivo de backup.');
      return false;
    }

    isRestoring = true;
    notifyListeners();

    try {
      final bool restored = await RestoreFile().restore(selectedBackup!);

      if (restored) {
        _messageUser();
      }
      return restored;
    } on PlatformException catch (e) {
      MessageUser.error(e.message ?? 'Erro ao restaurar banco.');
      return false;
    } catch (e) {
      MessageUser.error('Erro ao restaurar banco: $e');
      return false;
    } finally {
      isRestoring = false;
      notifyListeners();
    }
  }

  void _messageUser() => MessageUser.success('Banco restaurado com sucesso.');
}
