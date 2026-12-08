import 'package:material_ui/material_ui.dart';

import '../services/assignment_controller.dart';

Future<void> showAccountSheet(
  BuildContext context,
  AssignmentController controller,
) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => AccountSheet(controller: controller),
  );
}

class AccountSheet extends StatefulWidget {
  const AccountSheet({required this.controller, super.key});

  final AssignmentController controller;

  @override
  State<AccountSheet> createState() => _AccountSheetState();
}

class _AccountSheetState extends State<AccountSheet> {
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) => SafeArea(
        top: false,
        child: Container(
          width: double.infinity,
          padding: EdgeInsets.fromLTRB(
            22,
            14,
            22,
            22 + MediaQuery.viewInsetsOf(context).bottom,
          ),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
          ),
          child: SingleChildScrollView(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 37,
                      height: 4,
                      decoration: BoxDecoration(
                        color: const Color(0xffdce5f1),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                  const SizedBox(height: 21),
                  const Text(
                    'アカウントと同期',
                    style: TextStyle(fontSize: 19, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    widget.controller.syncMessage,
                    style: const TextStyle(
                      color: Color(0xff66758d),
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 18),
                  if (!widget.controller.hasCloudSetup)
                    _LocalOnlyCard()
                  else if (widget.controller.isSignedIn)
                    _signedInContent()
                  else
                    _signedOutContent(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _signedOutContent() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'ログインすると、課題をほかの端末にも同期できます。',
          style: TextStyle(color: Color(0xff52647f), fontSize: 13, height: 1.6),
        ),
        const SizedBox(height: 16),
        _providerButton(
          label: 'Googleアカウントで続ける',
          icon: Icons.account_circle_outlined,
          onPressed: () => _run(widget.controller.signInWithGoogle),
        ),
        const SizedBox(height: 9),
        _providerButton(
          label: 'Appleアカウントで続ける',
          icon: Icons.login_rounded,
          onPressed: () => _run(widget.controller.signInWithApple),
          outlined: true,
        ),
        const SizedBox(height: 11),
        const Text(
          'この端末に登録済みの課題は、ログイン後にアカウントへ同期します。',
          style: TextStyle(color: Color(0xff8492a7), fontSize: 10, height: 1.6),
        ),
      ],
    );
  }

  Widget _signedInContent() {
    final linked = widget.controller.linkedProviders;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xfff1f5fc),
            borderRadius: BorderRadius.circular(13),
          ),
          child: Row(
            children: [
              const CircleAvatar(
                radius: 18,
                backgroundColor: Color(0xffe8f0ff),
                child: Icon(
                  Icons.person_outline,
                  color: Color(0xff3265d4),
                  size: 19,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Text(
                  widget.controller.accountEmail ?? 'ログイン中',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (widget.controller.isSyncing)
                const SizedBox.square(
                  dimension: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              else
                const Icon(
                  Icons.cloud_done_outlined,
                  color: Color(0xff3265d4),
                  size: 18,
                ),
            ],
          ),
        ),
        const SizedBox(height: 17),
        const Text(
          'このアカウントにログインすれば、各端末で同じ課題を使えます。',
          style: TextStyle(color: Color(0xff52647f), fontSize: 12, height: 1.6),
        ),
        if (!linked.contains('google')) ...[
          const SizedBox(height: 13),
          _providerButton(
            label: 'Googleアカウントを連携',
            icon: Icons.account_circle_outlined,
            outlined: true,
            onPressed: () => _run(widget.controller.linkGoogleAccount),
          ),
        ],
        if (!linked.contains('apple')) ...[
          const SizedBox(height: 9),
          _providerButton(
            label: 'Appleアカウントを連携',
            icon: Icons.login_rounded,
            outlined: true,
            onPressed: () => _run(widget.controller.linkAppleAccount),
          ),
        ],
        const SizedBox(height: 9),
        TextButton.icon(
          onPressed: _busy ? null : () => _run(widget.controller.syncNow),
          icon: const Icon(Icons.sync, size: 17),
          label: const Text('今すぐ同期'),
        ),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            onPressed: _busy ? null : () => _run(widget.controller.signOut),
            child: const Text('ログアウト'),
          ),
        ),
      ],
    );
  }

  Widget _providerButton({
    required String label,
    required IconData icon,
    required Future<void> Function() onPressed,
    bool outlined = false,
  }) {
    final child = Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [Icon(icon, size: 19), const SizedBox(width: 9), Text(label)],
    );
    if (outlined) {
      return OutlinedButton(
        onPressed: _busy ? null : onPressed,
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(45),
          foregroundColor: const Color(0xff344767),
          side: const BorderSide(color: Color(0xffd8e3f1)),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(11),
          ),
        ),
        child: child,
      );
    }
    return FilledButton(
      onPressed: _busy ? null : onPressed,
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(45),
        backgroundColor: const Color(0xff1e4db7),
        foregroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
      ),
      child: child,
    );
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(_friendlyError(error))));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _friendlyError(Object error) {
    final message = error.toString().replaceFirst('Bad state: ', '');
    if (message.contains('manual identity linking')) {
      return 'Supabaseの設定でアカウント連携を有効にしてください。';
    }
    return message;
  }
}

class _LocalOnlyCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: const Color(0xfffff5e9),
        borderRadius: BorderRadius.circular(13),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.info_outline, color: Color(0xffb67b42), size: 18),
              SizedBox(width: 8),
              Text(
                '同期の設定がまだありません',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
            ],
          ),
          SizedBox(height: 8),
          Text(
            'いまはこの端末だけで使えます。SupabaseのURLと公開キーを設定すると、Google／Appleログインとクラウド同期が有効になります。手順はREADMEにあります。',
            style: TextStyle(
              color: Color(0xff796a56),
              fontSize: 11,
              height: 1.65,
            ),
          ),
        ],
      ),
    );
  }
}
