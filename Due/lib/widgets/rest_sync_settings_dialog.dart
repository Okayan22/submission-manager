import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';

import '../services/assignment_controller.dart';

Future<void> showRestSyncSettingsDialog(
  BuildContext context,
  AssignmentController controller,
) => showDialog<void>(
  context: context,
  builder: (_) => RestSyncSettingsDialog(controller: controller),
);

class RestSyncSettingsDialog extends StatefulWidget {
  const RestSyncSettingsDialog({required this.controller, super.key});

  final AssignmentController controller;

  @override
  State<RestSyncSettingsDialog> createState() => _RestSyncSettingsDialogState();
}

class _RestSyncSettingsDialogState extends State<RestSyncSettingsDialog> {
  late final TextEditingController _serverController;
  late final TextEditingController _apiKeyController;
  final _formKey = GlobalKey<FormState>();
  bool _hideApiKey = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _serverController = TextEditingController(
      text: widget.controller.serverUrl,
    );
    _apiKeyController = TextEditingController(text: widget.controller.apiKey);
  }

  @override
  void dispose() {
    _serverController.dispose();
    _apiKeyController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('自宅サーバーと同期'),
    content: SizedBox(
      width: 440,
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Tailscaleで接続できるサーバーURLを入力します。空欄ならこの端末だけに保存します。',
                style: TextStyle(color: Color(0xff66758d), fontSize: 13),
              ),
              const SizedBox(height: 18),
              TextFormField(
                controller: _serverController,
                keyboardType: TextInputType.url,
                autocorrect: false,
                decoration: InputDecoration(
                  labelText: 'サーバーURL',
                  hintText: kIsWeb
                      ? 'https://<ラズパイのMagicDNS名>'
                      : 'http://100.64.0.1:8000',
                  prefixIcon: const Icon(Icons.dns_outlined),
                ),
                validator: (value) {
                  final text = value?.trim() ?? '';
                  if (text.isEmpty) return null;
                  final uri = Uri.tryParse(text);
                  final validScheme = kIsWeb
                      ? uri?.scheme == 'https'
                      : uri?.scheme == 'http' || uri?.scheme == 'https';
                  if (uri == null ||
                      !validScheme ||
                      uri.host.isEmpty ||
                      uri.userInfo.isNotEmpty ||
                      uri.hasQuery ||
                      uri.hasFragment) {
                    return kIsWeb
                        ? 'Web版ではHTTPSのURLを入力してください'
                        : 'http:// または https:// から始まるURLを入力してください';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _apiKeyController,
                obscureText: _hideApiKey,
                autocorrect: false,
                decoration: InputDecoration(
                  labelText: 'APIキー（任意）',
                  hintText: 'X-API-Keyとして送信',
                  prefixIcon: const Icon(Icons.key_outlined),
                  suffixIcon: IconButton(
                    tooltip: _hideApiKey ? 'キーを表示' : 'キーを隠す',
                    onPressed: () => setState(() => _hideApiKey = !_hideApiKey),
                    icon: Icon(
                      _hideApiKey
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'メールアドレスやアカウント登録は不要です。通信できないときも課題は端末に保存されます。',
                style: TextStyle(color: Color(0xff8491a5), fontSize: 12),
              ),
            ],
          ),
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: _saving ? null : () => Navigator.of(context).pop(),
        child: const Text('キャンセル'),
      ),
      FilledButton(
        onPressed: _saving ? null : _save,
        child: _saving
            ? const SizedBox(
                width: 17,
                height: 17,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Text('保存'),
      ),
    ],
  );

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await widget.controller.saveServerSettings(
        serverUrl: _serverController.text,
        apiKey: _apiKeyController.text,
      );
      if (mounted) Navigator.of(context).pop();
    } on FormatException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error.message)));
      setState(() => _saving = false);
    }
  }
}
