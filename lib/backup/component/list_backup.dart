import 'package:flutter/material.dart';
import 'package:planeje/backup/usercases/open_file.dart';

class ListBackup extends StatelessWidget {
  const ListBackup({
    super.key,
    required this.backups,
    required this.onClickDelete,
    required this.onClickShare,
  });

  final List<BackupItem> backups;
  final Function(BuildContext, BackupItem) onClickDelete;
  final Function(BackupItem) onClickShare;

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      itemCount: backups.length,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemBuilder: (context, index) {
        final BackupItem backup = backups[index];
        return Padding(
          padding: const EdgeInsets.only(top: 15, bottom: 5),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(flex: 8, child: Text(backup.name)),
              Expanded(
                child: GestureDetector(
                  onTap: () => onClickShare(backup),
                  child: const Icon(Icons.share, size: 18, color: Colors.blue),
                ),
              ),
              Expanded(
                child: GestureDetector(
                  onTap: () => onClickDelete(context, backup),
                  child: const Icon(Icons.delete, size: 18, color: Colors.red),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
