import 'dart:async';

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../models/assignment.dart';
import '../services/assignment_controller.dart';
import '../widgets/assignment_card.dart';
import '../widgets/assignment_form_dialog.dart';
import '../widgets/rest_sync_settings_dialog.dart';
import '../widgets/submission_history_dialog.dart';

enum _ListMode { pending, completed }

enum _CompletedMenuAction { retention, deleteAll }

class HomeScreen extends StatefulWidget {
  const HomeScreen({required this.controller, super.key});

  final AssignmentController controller;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  _ListMode _mode = _ListMode.pending;
  Timer? _clock;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _clock = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(widget.controller.syncNow());
      unawaited(widget.controller.refreshNotificationPermission());
      setState(() {});
    }
  }

  @override
  void dispose() {
    _clock?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) => Scaffold(
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final sidePadding = constraints.maxWidth < 620 ? 20.0 : 52.0;
              return Column(
                children: [
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      sidePadding,
                      18,
                      sidePadding,
                      0,
                    ),
                    child: _topBar(context),
                  ),
                  Expanded(
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1000),
                        child: ListView(
                          padding: EdgeInsets.fromLTRB(
                            sidePadding,
                            constraints.maxWidth < 620 ? 40 : 62,
                            sidePadding,
                            48,
                          ),
                          children: [
                            _intro(context, constraints.maxWidth),
                            const SizedBox(height: 34),
                            _listHeader(context),
                            const SizedBox(height: 16),
                            _assignmentList(context),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      sidePadding,
                      0,
                      sidePadding,
                      10,
                    ),
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: _syncStatus(),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _syncStatus() => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(
        widget.controller.isSyncing
            ? Icons.sync
            : widget.controller.hasRestSyncConfigured
            ? widget.controller.syncMessage == '同期済み'
                  ? Icons.cloud_done_outlined
                  : Icons.cloud_off_outlined
            : Icons.phone_iphone_outlined,
        size: 14,
        color: const Color(0xff8491a5),
      ),
      const SizedBox(width: 6),
      Text(
        widget.controller.syncMessage,
        style: const TextStyle(color: Color(0xff8491a5), fontSize: 11),
      ),
    ],
  );

  Widget _topBar(BuildContext context) {
    final today = DateFormat('M月d日（E）', 'ja_JP').format(DateTime.now());
    return Row(
      children: [
        const _Brand(),
        const Spacer(),
        if (MediaQuery.sizeOf(context).width > 520) ...[
          Text(
            today,
            style: const TextStyle(color: Color(0xff66758d), fontSize: 12),
          ),
          const SizedBox(width: 14),
        ],
        Tooltip(
          message: '提出の記録',
          child: IconButton(
            onPressed: () =>
                showSubmissionHistoryDialog(context, widget.controller),
            icon: const Icon(Icons.insights_outlined, color: Color(0xff526680)),
          ),
        ),
        Tooltip(
          message: widget.controller.notificationsEnabled
              ? '締切通知をオフにする'
              : '締切通知を有効にする',
          child: IconButton(
            onPressed: widget.controller.notificationsEnabled
                ? _disableNotifications
                : _enableNotifications,
            icon: Icon(
              widget.controller.notificationsEnabled
                  ? Icons.notifications_active_outlined
                  : Icons.notifications_none,
              color: widget.controller.notificationsEnabled
                  ? const Color(0xff3265d4)
                  : const Color(0xff8491a5),
            ),
          ),
        ),
        Tooltip(
          message: '同期（更新）: ${widget.controller.syncMessage}',
          child: IconButton(
            onPressed: widget.controller.isSyncing
                ? null
                : () => unawaited(widget.controller.syncNow()),
            icon: widget.controller.isSyncing
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.sync, color: Color(0xff3265d4)),
          ),
        ),
        Tooltip(
          message: '自宅サーバー設定',
          child: IconButton(
            onPressed: () =>
                showRestSyncSettingsDialog(context, widget.controller),
            icon: const Icon(Icons.settings_outlined, color: Color(0xff526680)),
          ),
        ),
      ],
    );
  }

  Future<void> _enableNotifications() async {
    final enabled = await widget.controller.enableNotifications();
    if (!mounted) return;
    if (enabled) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('締切通知を有効にしました。')));
      return;
    }

    await _showNotificationPermissionDialog();
  }

  Future<void> _showNotificationPermissionDialog() async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: const Icon(
          Icons.notifications_off_outlined,
          color: Color(0xff3265d4),
        ),
        title: const Text('通知を許可してください'),
        content: const Text('通知がオフになっています。設定で通知を許可すると、提出期限の前にお知らせします。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('あとで'),
          ),
          FilledButton.icon(
            onPressed: () async {
              Navigator.of(dialogContext).pop();
              final opened = await widget.controller.openNotificationSettings();
              if (!opened && mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('端末の設定からPaceの通知をオンにしてください。')),
                );
              }
            },
            icon: const Icon(Icons.settings_outlined),
            label: const Text('設定を開く'),
          ),
        ],
      ),
    );
  }

  Future<void> _disableNotifications() async {
    await widget.controller.disableNotifications();
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('締切通知をオフにしました。')));
  }

  Widget _intro(BuildContext context, double screenWidth) {
    final compact = screenWidth < 640;
    final copy = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _SmallDot(color: Color(0xff6ea2f5), size: 7),
            SizedBox(width: 9),
            Text(
              'YOUR ASSIGNMENTS',
              style: TextStyle(
                color: Color(0xff3265d4),
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.7,
              ),
            ),
          ],
        ),
        const SizedBox(height: 15),
        Text(
          '締切に、余裕を。',
          style: TextStyle(
            fontSize: compact ? 31 : 42,
            fontWeight: FontWeight.w600,
            letterSpacing: -1.8,
            color: const Color(0xff142c4f),
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          '課題と締切をまとめて、次の一歩を軽く。',
          style: TextStyle(color: Color(0xff66758d), fontSize: 13, height: 1.7),
        ),
      ],
    );

    final addButton = FilledButton.icon(
      onPressed: () => _openForm(context),
      icon: const Icon(Icons.add, size: 18),
      label: const Text('課題を追加'),
      style: FilledButton.styleFrom(
        backgroundColor: const Color(0xff1e4db7),
        foregroundColor: Colors.white,
        minimumSize: const Size(140, 46),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
      ),
    );

    if (compact) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [copy, const SizedBox(height: 20), addButton],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(child: copy),
        const SizedBox(width: 24),
        addButton,
      ],
    );
  }

  Widget _listHeader(BuildContext context) {
    final pendingCount = widget.controller.pendingAssignments.length;
    final completedCount = widget.controller.completedAssignments.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            _TabLabel(
              label: '提出待ち',
              count: pendingCount,
              selected: _mode == _ListMode.pending,
              onTap: () => setState(() => _mode = _ListMode.pending),
            ),
            const SizedBox(width: 22),
            _TabLabel(
              label: '提出済み',
              count: completedCount,
              selected: _mode == _ListMode.completed,
              onTap: () => setState(() => _mode = _ListMode.completed),
            ),
            if (_mode == _ListMode.completed) ...[
              const Spacer(),
              PopupMenuButton<_CompletedMenuAction>(
                tooltip: '提出済み課題の操作',
                icon: const Icon(Icons.more_horiz, color: Color(0xff526680)),
                onSelected: (action) {
                  switch (action) {
                    case _CompletedMenuAction.retention:
                      unawaited(_showRetentionDialog(context));
                      break;
                    case _CompletedMenuAction.deleteAll:
                      unawaited(_confirmDeleteAllCompleted(context));
                      break;
                  }
                },
                itemBuilder: (context) => [
                  const PopupMenuItem(
                    value: _CompletedMenuAction.retention,
                    child: Text('保存件数を設定'),
                  ),
                  PopupMenuItem(
                    value: _CompletedMenuAction.deleteAll,
                    enabled: completedCount > 0,
                    child: const Text('提出済みを一括削除'),
                  ),
                ],
              ),
            ],
          ],
        ),
        const SizedBox(height: 12),
        if (_mode == _ListMode.pending)
          const Wrap(
            spacing: 11,
            runSpacing: 7,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _LegendDot(color: Color(0xff91b6f7), text: '1日前'),
              _LegendDot(color: Color(0xff4e7dd2), text: '5時間前'),
              _LegendDot(color: Color(0xff234a8a), text: '1時間前'),
            ],
          )
        else
          Text(
            widget.controller.completedRetentionLimit ==
                    AssignmentController.keepAllCompleted
                ? '保存上限なし'
                : '最新${widget.controller.completedRetentionLimit}件を保存',
            style: const TextStyle(color: Color(0xff8796ad), fontSize: 10),
          ),
        const SizedBox(height: 14),
        const Divider(height: 1, color: Color(0xffdce5f1)),
      ],
    );
  }

  Widget _assignmentList(BuildContext context) {
    final isPending = _mode == _ListMode.pending;
    final items = isPending
        ? widget.controller.pendingAssignments
        : widget.controller.completedAssignments;
    if (items.isEmpty) return _emptyState(isPending);
    return Column(
      children: [
        for (final assignment in items) ...[
          AssignmentCard(
            assignment: assignment,
            onEdit: () => _openForm(context, assignment: assignment),
            onComplete: () => unawaited(
              widget.controller.setCompleted(assignment, !assignment.completed),
            ),
            onDelete: () => _confirmDelete(context, assignment),
          ),
          const SizedBox(height: 12),
        ],
      ],
    );
  }

  Widget _emptyState(bool isPending) {
    return Container(
      constraints: const BoxConstraints(minHeight: 280),
      alignment: Alignment.center,
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: .55),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xffdce5f1)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              color: const Color(0xffeaf2ff),
              borderRadius: BorderRadius.circular(19),
            ),
            child: Icon(
              isPending ? Icons.grid_view_rounded : Icons.check_rounded,
              color: const Color(0xff3265d4),
              size: 27,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            isPending ? '提出物はまだありません' : '提出済みの課題はありません',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 7),
          Text(
            isPending
                ? '課題名と提出日時を登録して、\n締切までの時間を見えるようにしましょう。'
                : '提出した課題は、ここにまとまります。',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Color(0xff66758d),
              fontSize: 12,
              height: 1.7,
            ),
          ),
          if (isPending) ...[
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: () => _openForm(context),
              icon: const Icon(Icons.add, size: 17),
              label: const Text('最初の課題を追加'),
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xff1e4db7),
                foregroundColor: Colors.white,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _openForm(BuildContext context, {Assignment? assignment}) async {
    await showDialog<void>(
      context: context,
      builder: (_) => AssignmentFormDialog(
        controller: widget.controller,
        assignment: assignment,
      ),
    );
  }

  Future<void> _confirmDelete(
    BuildContext context,
    Assignment assignment,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('課題を削除しますか？'),
        content: Text('「${assignment.title}」をリストから削除します。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('キャンセル'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('削除する'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await widget.controller.deleteAssignment(assignment);
    }
  }

  Future<void> _showRetentionDialog(BuildContext context) async {
    var selected = widget.controller.completedRetentionLimit;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) {
          final count = widget.controller.completedAssignments.length;
          final removed = selected == AssignmentController.keepAllCompleted
              ? 0
              : (count - selected).clamp(0, count);
          return AlertDialog(
            title: const Text('提出済みの保存件数'),
            content: SizedBox(
              width: 390,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    '上限を超えたときは、提出した日時が古い課題から自動で削除します。',
                    style: TextStyle(
                      color: Color(0xff66758d),
                      fontSize: 12,
                      height: 1.55,
                    ),
                  ),
                  const SizedBox(height: 10),
                  for (final limit
                      in AssignmentController.completedRetentionOptions)
                    Material(
                      color: Colors.transparent,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(9),
                        onTap: () => setDialogState(() => selected = limit),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 7),
                          child: Row(
                            children: [
                              Icon(
                                selected == limit
                                    ? Icons.radio_button_checked
                                    : Icons.radio_button_unchecked,
                                size: 20,
                                color: selected == limit
                                    ? const Color(0xff3265d4)
                                    : const Color(0xff9aa9bc),
                              ),
                              const SizedBox(width: 11),
                              Text(
                                limit == AssignmentController.keepAllCompleted
                                    ? 'すべて保存'
                                    : '$limit件まで',
                                style: const TextStyle(
                                  color: Color(0xff344767),
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  if (removed > 0)
                    Text(
                      '現在$count件あるため、保存すると古い$removed件が削除されます。',
                      style: const TextStyle(
                        color: Color(0xffa64e45),
                        fontSize: 11,
                        height: 1.5,
                      ),
                    ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: const Text('キャンセル'),
              ),
              FilledButton(
                onPressed: () async {
                  await widget.controller.setCompletedRetentionLimit(selected);
                  if (dialogContext.mounted) Navigator.of(dialogContext).pop();
                },
                child: const Text('保存する'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _confirmDeleteAllCompleted(BuildContext context) async {
    final count = widget.controller.completedAssignments.length;
    if (count == 0) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('提出済みを一括削除しますか？'),
        content: Text('保存中の$count件を削除します。提出記録のグラフや教科別集計からも外れます。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('キャンセル'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('一括削除'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final deleted = await widget.controller.deleteAllCompletedAssignments();
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text('提出済みの$deleted件を削除しました。')));
  }
}

class _Brand extends StatelessWidget {
  const _Brand();

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 35,
          height: 35,
          decoration: BoxDecoration(
            color: const Color(0xffe8f0ff),
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Center(
            child: Wrap(
              spacing: 4,
              runSpacing: 4,
              children: [
                _SmallDot(color: Color(0xff3265d4), size: 5),
                _SmallDot(color: Color(0xffafc8f4), size: 5),
                _SmallDot(color: Color(0xffafc8f4), size: 5),
                _SmallDot(color: Color(0xff3265d4), size: 5),
              ],
            ),
          ),
        ),
        const SizedBox(width: 10),
        const Text(
          'PACE',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            letterSpacing: 2.1,
          ),
        ),
      ],
    );
  }
}

class _TabLabel extends StatelessWidget {
  const _TabLabel({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                color: selected
                    ? const Color(0xff142c4f)
                    : const Color(0xff8a99af),
                fontSize: 13,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
              ),
            ),
            const SizedBox(width: 6),
            Text(
              '$count',
              style: const TextStyle(color: Color(0xff8a99af), fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.text});

  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _SmallDot(color: color, size: 6),
        const SizedBox(width: 6),
        Text(
          text,
          style: const TextStyle(color: Color(0xff8492a7), fontSize: 10),
        ),
      ],
    );
  }
}

class _SmallDot extends StatelessWidget {
  const _SmallDot({required this.color, required this.size});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}
