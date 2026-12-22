import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../models/assignment.dart';
import '../models/dashboard_options.dart';
import '../services/assignment_controller.dart';
import '../theme/due_theme.dart';
import '../widgets/assignment_card.dart';
import '../widgets/assignment_form_dialog.dart';
import '../widgets/assignment_views.dart';
import '../widgets/dashboard_controls.dart';
import '../widgets/dashboard_summary.dart';
import '../widgets/rest_sync_settings_dialog.dart';
import '../widgets/submission_history_dialog.dart';
import '../widgets/upcoming_timeline.dart';

enum _CompletedMenuAction { retention, deleteAll }

class HomeScreen extends StatefulWidget {
  const HomeScreen({required this.controller, super.key});

  final AssignmentController controller;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  DashboardDestination _destination = DashboardDestination.all;
  AssignmentDisplayMode _displayMode = AssignmentDisplayMode.list;
  AssignmentFilter _filter = AssignmentFilter.all;
  AssignmentSort _sort = AssignmentSort.deadline;
  DateTime _calendarMonth = DateTime(DateTime.now().year, DateTime.now().month);
  DateTime _selectedCalendarDate = DateTime.now();
  Timer? _clock;

  AssignmentController get controller => widget.controller;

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
      unawaited(controller.syncNow());
      unawaited(controller.refreshNotificationPermission());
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
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) => LayoutBuilder(
      builder: (context, constraints) {
        final showTimeline = constraints.maxWidth >= 1280;

        return CallbackShortcuts(
          bindings: {
            const SingleActivator(LogicalKeyboardKey.keyN):
                _addAssignmentShortcut,
          },
          child: Scaffold(
            backgroundColor: DuePalette.background,
            body: SafeArea(
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      children: [
                        _TopBar(
                          syncMessage: controller.syncMessage,
                          isSyncing: controller.isSyncing,
                          notificationsEnabled: controller.notificationsEnabled,
                          showDate: constraints.maxWidth >= 780,
                          onHistory: _openHistory,
                          onNotifications: controller.notificationsEnabled
                              ? _disableNotifications
                              : _enableNotifications,
                          onSync: () => unawaited(controller.syncNow()),
                          onSettings: _openSettings,
                        ),
                        Expanded(
                          child: _dashboardContent(
                            constraints: constraints,
                            showTimeline: showTimeline,
                          ),
                        ),
                        _SyncFooter(
                          status: controller.syncMessage,
                          isSyncing: controller.isSyncing,
                          isConfigured: controller.hasRestSyncConfigured,
                        ),
                      ],
                    ),
                  ),
                  if (showTimeline)
                    SizedBox(
                      width: 264,
                      child: Container(
                        decoration: const BoxDecoration(
                          color: DuePalette.surface,
                          border: Border(
                            left: BorderSide(color: DuePalette.border),
                          ),
                        ),
                        child: UpcomingTimelinePanel(
                          assignments: _activeAssignments
                              .where((item) => !item.completed)
                              .toList(),
                          onAssignmentTap: _editAssignment,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    ),
  );

  Widget _dashboardContent({
    required BoxConstraints constraints,
    required bool showTimeline,
  }) {
    final assignments = _visibleAssignments;
    final all = _activeAssignments;
    final selectedDay = assignments
        .where((item) => isSameCalendarDay(item.dueAt, _selectedCalendarDate))
        .toList();

    return CustomScrollView(
      key: const PageStorageKey('due-dashboard-scroll'),
      slivers: [
        SliverPadding(
          padding: EdgeInsets.fromLTRB(
            constraints.maxWidth < 600 ? 16 : 25,
            22,
            constraints.maxWidth < 600 ? 16 : 25,
            12,
          ),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _DashboardHeading(
                  destination: _destination,
                  onAdd: _addAssignment,
                  completedMenu: _destination == DashboardDestination.completed
                      ? _completedMenu()
                      : null,
                ),
                const SizedBox(height: 18),
                DashboardSummary(
                  pendingCount: controller.pendingAssignments.length,
                  dueWithinDayCount: _dueWithinDayCount,
                  weeklyDeadlineCount: _weeklyDeadlineCount,
                  completedThisMonthCount: _completedThisMonthCount,
                  completionPercent: _completionPercent,
                ),
                const SizedBox(height: 18),
                DashboardControls(
                  displayMode: _displayMode,
                  filter: _filter,
                  sort: _sort,
                  onDisplayModeChanged: (mode) => setState(() {
                    _displayMode = mode;
                    if (mode == AssignmentDisplayMode.calendar) {
                      _destination = DashboardDestination.calendar;
                    } else if (_destination == DashboardDestination.calendar) {
                      _destination = DashboardDestination.all;
                    }
                  }),
                  onFilterChanged: (value) => setState(() => _filter = value),
                  onSortChanged: (value) => setState(() => _sort = value),
                ),
              ],
            ),
          ),
        ),
        ..._assignmentSlivers(
          context: context,
          assignments: assignments,
          selectedDay: selectedDay,
        ),
        if (!showTimeline && _displayMode != AssignmentDisplayMode.timeline)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
            sliver: SliverToBoxAdapter(
              child: UpcomingTimelinePanel(
                assignments: all.where((item) => !item.completed).toList(),
                onAssignmentTap: _editAssignment,
                compact: true,
              ),
            ),
          ),
        const SliverToBoxAdapter(child: SizedBox(height: 18)),
      ],
    );
  }

  List<Widget> _assignmentSlivers({
    required BuildContext context,
    required List<Assignment> assignments,
    required List<Assignment> selectedDay,
  }) {
    final padding = MediaQuery.sizeOf(context).width < 600 ? 16.0 : 25.0;
    if (_displayMode == AssignmentDisplayMode.calendar) {
      return [
        SliverPadding(
          padding: EdgeInsets.fromLTRB(padding, 0, padding, 0),
          sliver: SliverToBoxAdapter(
            child: CalendarBrowser(
              month: _calendarMonth,
              selectedDate: _selectedCalendarDate,
              assignments: assignments,
              onMonthChanged: (month) => setState(() => _calendarMonth = month),
              onDateSelected: (date) => setState(() {
                _selectedCalendarDate = date;
                _calendarMonth = DateTime(date.year, date.month);
              }),
            ),
          ),
        ),
        SliverPadding(
          padding: EdgeInsets.fromLTRB(padding, 17, padding, 8),
          sliver: SliverToBoxAdapter(
            child: Text(
              '${DateFormat('M月d日（E）', 'ja_JP').format(_selectedCalendarDate)}の課題',
              style: const TextStyle(
                color: DuePalette.text,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
        ..._listSlivers(
          selectedDay,
          horizontalPadding: padding,
          emptyTitle: 'この日に締切の課題はありません',
          emptyDetail: '別の日を選ぶと、その日の提出予定を確認できます。',
        ),
      ];
    }

    if (_displayMode == AssignmentDisplayMode.kanban) {
      if (assignments.isEmpty) {
        return _emptySlivers(assignments, padding);
      }
      return [
        SliverPadding(
          padding: EdgeInsets.fromLTRB(padding, 0, padding, 8),
          sliver: SliverToBoxAdapter(
            child: KanbanBoard(
              assignments: assignments,
              onEdit: _editAssignment,
              onComplete: (assignment) => unawaited(
                controller.setCompleted(assignment, !assignment.completed),
              ),
              onDelete: (assignment) => unawaited(_confirmDelete(assignment)),
            ),
          ),
        ),
      ];
    }

    if (assignments.isEmpty) return _emptySlivers(assignments, padding);
    return _listSlivers(
      assignments,
      horizontalPadding: padding,
      showDateHeaders: _displayMode == AssignmentDisplayMode.timeline,
    );
  }

  List<Widget> _emptySlivers(List<Assignment> assignments, double padding) => [
    SliverPadding(
      padding: EdgeInsets.fromLTRB(padding, 0, padding, 0),
      sliver: SliverToBoxAdapter(
        child: _EmptyAssignments(
          title: _emptyTitle(assignments),
          detail: _emptyDetail(assignments),
          canReset: _hasActiveFilters,
          onReset: _resetFilters,
        ),
      ),
    ),
  ];

  List<Widget> _listSlivers(
    List<Assignment> assignments, {
    required double horizontalPadding,
    String? emptyTitle,
    String? emptyDetail,
    bool showDateHeaders = false,
  }) {
    if (assignments.isEmpty) {
      return [
        SliverPadding(
          padding: EdgeInsets.fromLTRB(
            horizontalPadding,
            0,
            horizontalPadding,
            0,
          ),
          sliver: SliverToBoxAdapter(
            child: _EmptyAssignments(
              title: emptyTitle ?? _emptyTitle(assignments),
              detail: emptyDetail ?? _emptyDetail(assignments),
              canReset: _hasActiveFilters,
              onReset: _resetFilters,
            ),
          ),
        ),
      ];
    }
    return [
      SliverPadding(
        padding: EdgeInsets.fromLTRB(
          horizontalPadding,
          0,
          horizontalPadding,
          0,
        ),
        sliver: SliverList(
          delegate: SliverChildBuilderDelegate(
            (context, index) {
              final assignment = assignments[index];
              final beginsDay =
                  showDateHeaders &&
                  (index == 0 ||
                      !isSameCalendarDay(
                        assignment.dueAt,
                        assignments[index - 1].dueAt,
                      ));
              return Padding(
                padding: const EdgeInsets.only(bottom: 9),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (beginsDay)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(3, 8, 0, 8),
                        child: Text(
                          DateFormat(
                            'M月d日（E）',
                            'ja_JP',
                          ).format(assignment.dueAt),
                          style: const TextStyle(
                            color: DuePalette.muted,
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    AssignmentCard(
                      assignment: assignment,
                      onEdit: () => _editAssignment(assignment),
                      onComplete: () => unawaited(
                        controller.setCompleted(
                          assignment,
                          !assignment.completed,
                        ),
                      ),
                      onDelete: () => unawaited(_confirmDelete(assignment)),
                    ),
                  ],
                ),
              );
            },
            childCount: assignments.length,
            addAutomaticKeepAlives: false,
          ),
        ),
      ),
    ];
  }

  Widget _completedMenu() => PopupMenuButton<_CompletedMenuAction>(
    tooltip: '完了済みの操作',
    onSelected: (action) {
      switch (action) {
        case _CompletedMenuAction.retention:
          unawaited(_showRetentionDialog());
          break;
        case _CompletedMenuAction.deleteAll:
          unawaited(_confirmDeleteAllCompleted());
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
        enabled: controller.completedAssignments.isNotEmpty,
        child: const Text('完了済みを一括削除'),
      ),
    ],
    child: Container(
      height: 38,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: DuePalette.surface,
        border: Border.all(color: DuePalette.border),
        borderRadius: BorderRadius.circular(8),
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.more_horiz, size: 17, color: DuePalette.muted),
          SizedBox(width: 4),
          Text('操作', style: TextStyle(color: DuePalette.muted, fontSize: 10)),
        ],
      ),
    ),
  );

  List<Assignment> get _activeAssignments => controller.assignments
      .where((assignment) => !assignment.deleted)
      .toList();

  int get _urgentCount => _activeAssignments
      .where((assignment) => !assignment.completed)
      .where((assignment) {
        final remaining = assignment.dueAt.difference(DateTime.now());
        return !remaining.isNegative && remaining <= const Duration(hours: 24);
      })
      .length;

  int get _dueWithinDayCount => _urgentCount;

  int get _weeklyDeadlineCount {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final monday = today.subtract(
      Duration(days: today.weekday - DateTime.monday),
    );
    final nextMonday = monday.add(const Duration(days: 7));
    return controller.pendingAssignments
        .where(
          (item) =>
              !item.dueAt.isBefore(now) && item.dueAt.isBefore(nextMonday),
        )
        .length;
  }

  int get _completedThisMonthCount {
    final now = DateTime.now();
    return controller.completedAssignments.where((item) {
      final completedAt = item.submissionRecordedAt;
      return completedAt != null &&
          completedAt.year == now.year &&
          completedAt.month == now.month;
    }).length;
  }

  int get _completionPercent {
    final all = _activeAssignments;
    if (all.isEmpty) return 0;
    final completed = all.where((item) => item.completed).length;
    return (completed * 100 / all.length).round();
  }

  bool get _hasActiveFilters => _filter != AssignmentFilter.all;

  List<Assignment> get _visibleAssignments {
    final now = DateTime.now();
    Iterable<Assignment> items = switch (_destination) {
      DashboardDestination.home => controller.pendingAssignments,
      DashboardDestination.all ||
      DashboardDestination.calendar => _activeAssignments,
      DashboardDestination.urgent => controller.pendingAssignments.where((
        item,
      ) {
        final remaining = item.dueAt.difference(now);
        return !remaining.isNegative && remaining <= const Duration(hours: 24);
      }),
      DashboardDestination.completed => controller.completedAssignments,
    };

    items = switch (_filter) {
      AssignmentFilter.all => items,
      AssignmentFilter.pending => items.where((item) => !item.completed),
      AssignmentFilter.dueSoon => items.where((item) {
        final remaining = item.dueAt.difference(now);
        return !item.completed &&
            !remaining.isNegative &&
            remaining <= const Duration(hours: 24);
      }),
      AssignmentFilter.overdue => items.where(
        (item) => !item.completed && item.dueAt.isBefore(now),
      ),
      AssignmentFilter.completed => items.where((item) => item.completed),
    };
    final sorted = items.toList();
    switch (_sort) {
      case AssignmentSort.deadline:
        sorted.sort((a, b) => a.dueAt.compareTo(b.dueAt));
        break;
      case AssignmentSort.priority:
        sorted.sort((a, b) {
          final priority = _priority(a, now).compareTo(_priority(b, now));
          return priority != 0 ? priority : a.dueAt.compareTo(b.dueAt);
        });
        break;
      case AssignmentSort.course:
        sorted.sort((a, b) {
          final course = a.course.toLowerCase().compareTo(
            b.course.toLowerCase(),
          );
          return course != 0 ? course : a.dueAt.compareTo(b.dueAt);
        });
        break;
    }
    if (_displayMode == AssignmentDisplayMode.timeline) {
      sorted.sort((a, b) => a.dueAt.compareTo(b.dueAt));
    }
    return sorted;
  }

  int _priority(Assignment assignment, DateTime now) {
    if (assignment.completed) return 3;
    if (assignment.dueAt.isBefore(now)) return 0;
    if (assignment.dueAt.difference(now) <= const Duration(hours: 24)) return 1;
    if (assignment.dueAt.difference(now) <= const Duration(days: 3)) return 2;
    return 3;
  }

  String _emptyTitle(List<Assignment> assignments) {
    if (assignments.isNotEmpty) return '課題が見つかりません';
    if (_filter != AssignmentFilter.all) {
      return '条件に合う課題がありません';
    }
    return switch (_destination) {
      DashboardDestination.home || DashboardDestination.all => '課題はまだありません',
      DashboardDestination.urgent => '締切間近の課題はありません',
      DashboardDestination.calendar => 'この月に締切の課題はありません',
      DashboardDestination.completed => '完了済みの課題はありません',
    };
  }

  String _emptyDetail(List<Assignment> assignments) {
    if (_filter != AssignmentFilter.all) {
      return 'フィルターを変えると、別の課題が表示されます。';
    }
    return assignments.isEmpty &&
            (_destination == DashboardDestination.home ||
                _destination == DashboardDestination.all)
        ? '右上の「課題を追加」から、提出物を登録できます。'
        : '締切やステータスに合う課題がここに表示されます。';
  }

  void _resetFilters() {
    setState(() {
      _filter = AssignmentFilter.all;
      _destination = DashboardDestination.all;
    });
  }

  void _addAssignment() => unawaited(_openForm());

  void _addAssignmentShortcut() => _addAssignment();

  Future<void> _openForm({Assignment? assignment}) async {
    await showDialog<void>(
      context: context,
      builder: (_) =>
          AssignmentFormDialog(controller: controller, assignment: assignment),
    );
  }

  void _editAssignment(Assignment assignment) =>
      unawaited(_openForm(assignment: assignment));

  Future<void> _openSettings() =>
      showRestSyncSettingsDialog(context, controller);

  Future<void> _openHistory() =>
      showSubmissionHistoryDialog(context, controller);

  Future<void> _confirmDelete(Assignment assignment) async {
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
    if (confirmed == true) await controller.deleteAssignment(assignment);
  }

  Future<void> _showRetentionDialog() async {
    var selected = controller.completedRetentionLimit;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) {
          final count = controller.completedAssignments.length;
          final removed = selected == AssignmentController.keepAllCompleted
              ? 0
              : (count - selected).clamp(0, count);
          return AlertDialog(
            title: const Text('完了済みの保存件数'),
            content: SizedBox(
              width: 390,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    '上限を超えたときは、提出した日時が古い課題から自動で削除します。',
                    style: TextStyle(
                      color: DuePalette.muted,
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
                                    ? DuePalette.primary
                                    : DuePalette.faint,
                              ),
                              const SizedBox(width: 11),
                              Text(
                                limit == AssignmentController.keepAllCompleted
                                    ? 'すべて保存'
                                    : '$limit件まで',
                                style: const TextStyle(
                                  color: DuePalette.text,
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
                        color: DuePalette.danger,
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
                  await controller.setCompletedRetentionLimit(selected);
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

  Future<void> _confirmDeleteAllCompleted() async {
    final count = controller.completedAssignments.length;
    if (count == 0) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('完了済みを一括削除しますか？'),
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
    final deleted = await controller.deleteAllCompletedAssignments();
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text('完了済みの$deleted件を削除しました。')));
  }

  Future<void> _enableNotifications() async {
    final enabled = await controller.enableNotifications();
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
          color: DuePalette.primary,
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
              final opened = await controller.openNotificationSettings();
              if (!opened && mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('端末の設定からDueの通知をオンにしてください。')),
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
    await controller.disableNotifications();
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('締切通知をオフにしました。')));
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.syncMessage,
    required this.isSyncing,
    required this.notificationsEnabled,
    required this.showDate,
    required this.onHistory,
    required this.onNotifications,
    required this.onSync,
    required this.onSettings,
  });

  final String syncMessage;
  final bool isSyncing;
  final bool notificationsEnabled;
  final bool showDate;
  final VoidCallback onHistory;
  final VoidCallback onNotifications;
  final VoidCallback onSync;
  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 52,
      padding: EdgeInsets.symmetric(horizontal: showDate ? 22 : 10),
      decoration: const BoxDecoration(
        color: DuePalette.surface,
        border: Border(bottom: BorderSide(color: DuePalette.border)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'DUE',
                style: TextStyle(
                  color: DuePalette.primary,
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.5,
                ),
              ),
            ),
          ),
          if (showDate) ...[
            Text(
              DateFormat('M月d日（E）', 'ja_JP').format(DateTime.now()),
              style: const TextStyle(color: DuePalette.muted, fontSize: 10),
            ),
            const SizedBox(width: 9),
          ],
          _UtilityIcon(
            tooltip: '提出の記録',
            icon: Icons.insights_outlined,
            onPressed: onHistory,
          ),
          if (!kIsWeb)
            _UtilityIcon(
              tooltip: notificationsEnabled ? '通知をオフにする' : '通知をオンにする',
              icon: notificationsEnabled
                  ? Icons.notifications_active_outlined
                  : Icons.notifications_none_outlined,
              onPressed: onNotifications,
              active: notificationsEnabled,
            ),
          Tooltip(
            message: '同期（更新）: $syncMessage',
            child: IconButton(
              visualDensity: VisualDensity.compact,
              onPressed: isSyncing ? null : onSync,
              icon: isSyncing
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.sync, size: 18),
              color: DuePalette.muted,
            ),
          ),
          _UtilityIcon(
            tooltip: '自宅サーバー設定',
            icon: Icons.settings_outlined,
            onPressed: onSettings,
          ),
        ],
      ),
    );
  }
}

class _UtilityIcon extends StatelessWidget {
  const _UtilityIcon({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
    this.active = false,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onPressed;
  final bool active;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    child: IconButton(
      visualDensity: VisualDensity.compact,
      onPressed: onPressed,
      icon: Icon(icon, size: 18),
      color: active ? DuePalette.primary : DuePalette.muted,
    ),
  );
}

class _DashboardHeading extends StatelessWidget {
  const _DashboardHeading({
    required this.destination,
    required this.onAdd,
    this.completedMenu,
  });

  final DashboardDestination destination;
  final VoidCallback onAdd;
  final Widget? completedMenu;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final compact = constraints.maxWidth < 570;
      final title = switch (destination) {
        DashboardDestination.home ||
        DashboardDestination.all ||
        DashboardDestination.urgent ||
        DashboardDestination.completed => '課題一覧',
        DashboardDestination.calendar => 'カレンダー',
      };
      final addButton = _AddAssignmentButton(onPressed: onAdd);
      final trailing = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (completedMenu != null) ...[
            completedMenu!,
            const SizedBox(width: 8),
          ],
          addButton,
        ],
      );
      return compact
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _HeadingText(title: title),
                const SizedBox(height: 12),
                Align(alignment: Alignment.centerRight, child: trailing),
              ],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(child: _HeadingText(title: title)),
                trailing,
              ],
            );
    },
  );
}

class _HeadingText extends StatelessWidget {
  const _HeadingText({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        title,
        style: const TextStyle(
          color: DuePalette.text,
          fontSize: 22,
          height: 1.2,
          fontWeight: FontWeight.w700,
          letterSpacing: -.5,
        ),
      ),
      const SizedBox(height: 4),
      const Text(
        '締切までの時間を見える化して、余裕を持って進めましょう。',
        style: TextStyle(color: DuePalette.muted, fontSize: 10),
      ),
    ],
  );
}

class _AddAssignmentButton extends StatelessWidget {
  const _AddAssignmentButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => FilledButton(
    onPressed: onPressed,
    style: FilledButton.styleFrom(
      backgroundColor: DuePalette.primary,
      foregroundColor: Colors.white,
      minimumSize: const Size(0, 39),
      padding: const EdgeInsets.symmetric(horizontal: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.add, size: 16),
        const SizedBox(width: 5),
        const Text(
          '課題を追加',
          style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600),
        ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: .18),
            borderRadius: BorderRadius.circular(4),
          ),
          child: const Text(
            'N',
            style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700),
          ),
        ),
      ],
    ),
  );
}

class _EmptyAssignments extends StatelessWidget {
  const _EmptyAssignments({
    required this.title,
    required this.detail,
    required this.canReset,
    required this.onReset,
  });

  final String title;
  final String detail;
  final bool canReset;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minHeight: 190),
    width: double.infinity,
    padding: const EdgeInsets.all(24),
    decoration: BoxDecoration(
      color: DuePalette.surface,
      border: Border.all(color: DuePalette.border),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: 39,
          height: 39,
          decoration: BoxDecoration(
            color: DuePalette.primarySoft,
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Icon(
            Icons.inbox_outlined,
            color: DuePalette.primary,
            size: 20,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          title,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: DuePalette.text,
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          detail,
          textAlign: TextAlign.center,
          style: const TextStyle(color: DuePalette.muted, fontSize: 10),
        ),
        if (canReset) ...[
          const SizedBox(height: 7),
          TextButton(onPressed: onReset, child: const Text('条件をリセット')),
        ],
      ],
    ),
  );
}

class _SyncFooter extends StatelessWidget {
  const _SyncFooter({
    required this.status,
    required this.isSyncing,
    required this.isConfigured,
  });

  final String status;
  final bool isSyncing;
  final bool isConfigured;

  @override
  Widget build(BuildContext context) => Container(
    height: 32,
    padding: const EdgeInsets.symmetric(horizontal: 17),
    decoration: const BoxDecoration(
      color: DuePalette.surface,
      border: Border(top: BorderSide(color: DuePalette.border)),
    ),
    child: Align(
      alignment: Alignment.centerRight,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isSyncing
                ? Icons.sync
                : isConfigured
                ? status == '同期済み'
                      ? Icons.cloud_done_outlined
                      : Icons.cloud_off_outlined
                : Icons.phone_iphone_outlined,
            size: 13,
            color: DuePalette.muted,
          ),
          const SizedBox(width: 5),
          Text(
            status,
            style: const TextStyle(color: DuePalette.muted, fontSize: 9),
          ),
        ],
      ),
    ),
  );
}
