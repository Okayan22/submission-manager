import 'package:material_ui/material_ui.dart';

import '../models/dashboard_options.dart';
import '../theme/due_theme.dart';

class DashboardControls extends StatelessWidget {
  const DashboardControls({
    required this.displayMode,
    required this.filter,
    required this.sort,
    required this.onDisplayModeChanged,
    required this.onFilterChanged,
    required this.onSortChanged,
    super.key,
  });

  final AssignmentDisplayMode displayMode;
  final AssignmentFilter filter;
  final AssignmentSort sort;
  final ValueChanged<AssignmentDisplayMode> onDisplayModeChanged;
  final ValueChanged<AssignmentFilter> onFilterChanged;
  final ValueChanged<AssignmentSort> onSortChanged;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Container(
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: const Color(0xfff1f5f9),
            borderRadius: BorderRadius.circular(9),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final mode in AssignmentDisplayMode.values)
                _ViewTab(
                  mode: mode,
                  selected: displayMode == mode,
                  onTap: () => onDisplayModeChanged(mode),
                ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 12),
      Row(
        children: [
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final value in AssignmentFilter.values) ...[
                    _FilterPill(
                      filter: value,
                      selected: filter == value,
                      onTap: () => onFilterChanged(value),
                    ),
                    const SizedBox(width: 6),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          _SortMenu(sort: sort, onSelected: onSortChanged),
        ],
      ),
      const SizedBox(height: 12),
      const Divider(height: 1, color: DuePalette.border),
    ],
  );
}

class _ViewTab extends StatelessWidget {
  const _ViewTab({required this.mode, required this.selected, required this.onTap});

  final AssignmentDisplayMode mode;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (label, icon) = switch (mode) {
      AssignmentDisplayMode.list => ('リスト', Icons.view_list_outlined),
      AssignmentDisplayMode.kanban => ('カンバン', Icons.view_kanban_outlined),
      AssignmentDisplayMode.calendar => ('カレンダー', Icons.calendar_month_outlined),
      AssignmentDisplayMode.timeline => ('タイムライン', Icons.timeline_outlined),
    };
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 1),
      child: Material(
        color: selected ? DuePalette.surface : Colors.transparent,
        borderRadius: BorderRadius.circular(7),
        child: InkWell(
          borderRadius: BorderRadius.circular(7),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  icon,
                  size: 15,
                  color: selected ? DuePalette.primary : DuePalette.muted,
                ),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: TextStyle(
                    color: selected ? DuePalette.text : DuePalette.muted,
                    fontSize: 10,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _FilterPill extends StatelessWidget {
  const _FilterPill({
    required this.filter,
    required this.selected,
    required this.onTap,
  });

  final AssignmentFilter filter;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final label = switch (filter) {
      AssignmentFilter.all => 'すべて',
      AssignmentFilter.pending => '提出待ち',
      AssignmentFilter.dueSoon => '24時間以内',
      AssignmentFilter.overdue => '期限超過',
      AssignmentFilter.completed => '完了',
    };
    return Material(
      color: selected ? DuePalette.primarySoft : Colors.transparent,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
          decoration: BoxDecoration(
            border: Border.all(
              color: selected ? const Color(0xffbfdbfe) : Colors.transparent,
            ),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: selected ? DuePalette.primary : DuePalette.muted,
              fontSize: 10,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }
}

class _SortMenu extends StatelessWidget {
  const _SortMenu({required this.sort, required this.onSelected});

  final AssignmentSort sort;
  final ValueChanged<AssignmentSort> onSelected;

  @override
  Widget build(BuildContext context) => PopupMenuButton<AssignmentSort>(
    tooltip: '並べ替え',
    onSelected: onSelected,
    itemBuilder: (context) => [
      _sortItem(AssignmentSort.deadline, '締切順', Icons.schedule_outlined),
      _sortItem(AssignmentSort.priority, '優先度順', Icons.bolt_outlined),
      _sortItem(AssignmentSort.course, 'カテゴリ順', Icons.sell_outlined),
    ],
    child: Container(
      height: 32,
      padding: const EdgeInsets.symmetric(horizontal: 9),
      decoration: BoxDecoration(
        color: DuePalette.surface,
        border: Border.all(color: DuePalette.border),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.swap_vert, size: 15, color: DuePalette.muted),
          const SizedBox(width: 4),
          Text(
            switch (sort) {
              AssignmentSort.deadline => '締切順',
              AssignmentSort.priority => '優先度順',
              AssignmentSort.course => 'カテゴリ順',
            },
            style: const TextStyle(color: DuePalette.muted, fontSize: 10),
          ),
          const SizedBox(width: 2),
          const Icon(Icons.expand_more, size: 15, color: DuePalette.muted),
        ],
      ),
    ),
  );

  PopupMenuItem<AssignmentSort> _sortItem(
    AssignmentSort value,
    String label,
    IconData icon,
  ) => PopupMenuItem(
    value: value,
    child: Row(
      children: [
        Icon(icon, size: 16),
        const SizedBox(width: 9),
        Text(label),
        if (sort == value) ...[
          const Spacer(),
          const Icon(Icons.check, size: 16),
        ],
      ],
    ),
  );
}
