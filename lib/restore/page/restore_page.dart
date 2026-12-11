import 'package:flutter/material.dart';
import 'package:planeje/restore/controller/restore_controller.dart';
import 'package:planeje/widgets/button_custom.dart';
import 'package:planeje/widgets/persistent_footer_widget.dart';
import 'package:planeje/widgets/text_button_widget.dart';
import 'package:planeje/widgets/text_form_field_widget.dart';

class RestorePage extends StatelessWidget {
  RestorePage({super.key});

  final GlobalKey<FormState> restoreFormKey = GlobalKey<FormState>();
  final TextEditingController _fileName = TextEditingController();
  final RestoreController _restoreController = RestoreController();

  Future<bool?> _confirmRestore(BuildContext context, String fileName) {
    return showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          content: Text(
            'Deseja restaurar o banco?\n$fileName\n\nO banco de dados atual será substituído.',
            style: const TextStyle(color: Colors.black45, fontSize: 18),
          ),
          actions: <Widget>[
            Padding(
              padding: const EdgeInsets.only(left: 10.0, right: 15.0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(dialogContext).pop(true),
                    style: ButtonStyle(
                      foregroundColor: WidgetStateProperty.all(const Color.fromARGB(80, 0, 0, 0)),
                      padding: WidgetStateProperty.all(const EdgeInsets.symmetric(vertical: 6, horizontal: 30)),
                      textStyle: WidgetStateProperty.all(const TextStyle(fontSize: 18)),
                    ),
                    child: const Text('SIM'),
                  ),
                  TextButton(
                    onPressed: () => Navigator.of(dialogContext).pop(false),
                    style: ButtonStyle(
                      foregroundColor: WidgetStateProperty.all(const Color.fromARGB(80, 0, 0, 0)),
                      padding: WidgetStateProperty.all(const EdgeInsets.symmetric(vertical: 6, horizontal: 30)),
                      textStyle: WidgetStateProperty.all(const TextStyle(fontSize: 18)),
                    ),
                    child: const Text('NÃO'),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xffffffff),
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: const Color(0xffffffff),
        elevation: 0,
        title: const Text(
          'Restaurar banco',
          style: TextStyle(fontSize: 18, color: Colors.black54, fontWeight: FontWeight.bold),
        ),
      ),
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.only(top: 0.0),
          child: Form(
            key: restoreFormKey,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormFieldWidget(
                  controller: _fileName,
                  maxLine: 1,
                  hintText: 'Arquivo de backup',
                  keyboardType: TextInputType.text,
                  textArea: false,
                  readOnly: true,
                  autofocus: false,
                  suffixIcon: IconButton(
                    onPressed: () => _restoreController.pickFile(_fileName),
                    icon: const Icon(Icons.folder_open, color: Colors.black54),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 15),
                  child: SizedBox(
                    width: 180,
                    child: GestureDetector(
                      onTap: () => _restoreController.pickFile(_fileName),
                      child: ButtonCustom(
                        color: Colors.grey,
                        child: const Text('Selecionar arquivo', style: TextStyle(color: Colors.grey)),
                      ),
                    ),
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.only(left: 20, top: 30, right: 20),
                  child: Text(
                    'Selecione o arquivo de backup (.db) na pasta Downloads do aparelho. Ao restaurar, o banco de dados atual será substituído.',
                    style: TextStyle(color: Colors.black54, fontSize: 14),
                    textAlign: TextAlign.center,
                  ),
                ),
                ListenableBuilder(
                  listenable: _restoreController,
                  builder: (context, child) {
                    if (!_restoreController.isRestoring) return const SizedBox.shrink();
                    return const Padding(
                      padding: EdgeInsets.only(top: 25),
                      child: CircularProgressIndicator(),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
      persistentFooterButtons: [
        PersistentFooterWidget(
          children: [
            TextButtonWidget.back(() => Navigator.pop(context, false)),
            TextButtonWidget(
              label: 'RESTAURAR',
              onClick: () async {
                if (!restoreFormKey.currentState!.validate()) return;

                final bool? confirmed = await _confirmRestore(context, _fileName.text);
                if (confirmed != true) return;

                final bool restored = await _restoreController.restore(restoreFormKey);
                if (restored && context.mounted) {
                  Navigator.pop(context, true);
                }
              },
            ),
          ],
        ),
      ],
    );
  }
}
