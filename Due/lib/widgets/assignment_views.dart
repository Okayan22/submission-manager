import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../models/assignment.dart';
import '../theme/due_theme.dart';
import 'assignment_card.dart';

class KanbanBoard extends StatelessWidget {
  const KanbanBoard({
    required this.assignments,
    required this.onEdit,
    required this.onComplete,
    required this.onDelete,
    super.key,
  });

  final List<Assignment> assignments;
  final ValueChanged<Assignment> onEdit;
  final ValueChanged<Assignment> onComplete;
  final ValueChanged<Assignment> onDelete;

  @override
  Widget build(BuildContext context) {
    final pending = assignments.where((item) => !item.completed).toList();
    final completed = assignments.where((item) => item.completed).toList();
    return SizedBox(
      height: 430,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _KanbanColumn(
              label: '提出待ち',
              icon: Icons.radio_button_unchecked,
              color: DuePalette.primary,
              assignments: pending,
              onEdit: onEdit,
              onComplete: onComplete,
              onDelete: onDelete,
            ),
            const SizedBox(width: 12),
            _KanbanColumn(
              label: '完了',
              icon: Icons.check_circle_outline,
              color: DuePalette.success,
              assignments: completed,
              onEdit: onEdit,
              onComplete: onComplete,
              onDelete: onDelete,
            ),
          ],
        ),
      ),
    );
  }
}

class _KanbanColumn extends StatelessWidget {
  const _KanbanColumn({
    required this.label,
    required this.icon,
    required this.color,
    required this.assignments,
    required this.onEdit,
    required this.onComplete,
    required this.onDelete,
  });

  final String label;
  final IconData icon;
  final Color color;
  final List<Assignment> assignments;
  final ValueChanged<Assignment> onEdit;
  final ValueChanged<Assignment> onComplete;
  final ValueChanged<Assignment> onDelete;

  @override
  Widget build(BuildContext context) => Container(
    width: 300,
    height: 430,
    padding: const EdgeInsets.all(11),
    decoration: BoxDecoration(
      color: const Color(0xfff1f5f9),
      border: Border.all(color: DuePalette.border),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(3, 1, 3, 9),
          child: Row(
            children: [
              Icon(icon, color: color, size: 15),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(
                    color: DuePalette.text,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: DuePalette.surface,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '${assignments.length}',
                  style: const TextStyle(color: DuePalette.muted, fontSize: 9),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: assignments.isEmpty
              ? Center(
                  child: Text(
                    '$labelの課題はありません',
                    style: const TextStyle(
                      color: DuePalette.faint,
                      fontSize: 10,
                    ),
                  ),
                )
              : ListView.separated(
                  itemCount: assignments.length,
                  padding: const EdgeInsets.only(top: 2, bottom: 4),
                  separatorBuilder: (context, index) =>
                      const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final item = assignments[index];
                    return AssignmentCard(
                      assignment: item,
                      onEdit: () => onEdit(item),
                      onComplete: () => onComplete(item),
                      onDelete: () => onDelete(item),
                    );
                  },
                ),
        ),
      ],
    ),
  );
}

class CalendarBrowser extends StatelessWidget {
  const CalendarBrowser({
    required this.month,
    required this.selectedDate,
    required this.assignments,
    required this.onMonthChanged,
    required this.onDateSelected,
    super.key,
  });

  final DateTime month;
  final DateTime selectedDate;
  final List<Assignment> assignments;
  final ValueChanged<DateTime> onMonthChanged;
  final ValueChanged<DateTime> onDateSelected;

  @override
  Widget build(BuildContext context) {
    final firstOfMonth = DateTime(month.year, month.month, 1);
    final firstCell = firstOfMonth.subtract(
      Duration(days: firstOfMonth.weekday - DateTime.monday),
    );
    final counts = <DateTime, int>{};
    for (final assignment in assignments) {
      final due = assignment.dueAt;
      final date = DateTime(due.year, due.month, due.day);
      counts.update(date, (count) => count + 1, ifAbsent: () => 1);
    }
    final monthLabel = DateFormat('y年M月', 'ja_JP').format(month);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: DuePalette.surface,
        border: Border.all(color: DuePalette.border),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  monthLabel,
                  style: const TextStyle(
                    color: DuePalette.text,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              IconButton(
                tooltip: '前の月',
                visualDensity: VisualDensity.compact,
                onPressed: () => onMonthChanged(
                  DateTime(month.year, month.month - 1, 1),
                ),
                icon: const Icon(Icons.chevron_left, size: 18),
              ),
              IconButton(
                tooltip: '次の月',
                visualDensity: VisualDensity.compact,
                onPressed: () => onMonthChanged(
                  DateTime(month.year, month.month + 1, 1),
                ),
                icon: const Icon(Icons.chevron_right, size: 18),
              ),
            ],
          ),
          const SizedBox(height: 7),
          const Row(
            children: [
              _WeekdayLabel('月'),
              _WeekdayLabel('火'),
              _WeekdayLabel('水'),
              _WeekdayLabel('木'),
              _WeekdayLabel('金'),
              _WeekdayLabel('土'),
              _WeekdayLabel('日'),
            ],
          ),
          const SizedBox(height: 3),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: 42,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              mainAxisExtent: 38,
            ),
            itemBuilder: (context, index) {
              final date = firstCell.add(Duration(days: index));
              final inMonth = date.month == month.month;
              final selected = _sameDay(date, selectedDate);
              final isToday = _sameDay(date, DateTime.now());
              final count = counts[DateTime(date.year, date.month, date.day)] ?? 0;
              return Padding(
                padding: const EdgeInsets.all(1),
                child: Material(
                  color: selected ? DuePalette.primary : Colors.transparent,
                  borderRadius: BorderRadius.circular(8),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: inMonth ? () => onDateSelected(date) : null,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          '${date.day}',
                          style: TextStyle(
                            color: !inMonth
                                ? const Color(0xffcbd5e1)
                                : selected
                                ? Colors.white
                                : isToday
                                ? DuePalette.primary
                                : DuePalette.text,
                            fontSize: 10,
                            fontWeight: isToday || selected
                                ? FontWeight.w700
                                : FontWeight.w400,
                          ),
                        ),
                        const SizedBox(height: 2),
                        if (count > 0)
                          Container(
                            width: count > 1 ? 12 : 4,
                            height: 3,
                            decoration: BoxDecoration(
                              color: selected
                                  ? Colors.white
                                  : DuePalette.primary,
                              borderRadius: BorderRadius.circular(4),
                            ),
                          )
                        else
                          const SizedBox(height: 3),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 5),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: () => onDateSelected(DateTime.now()),
              child: const Text('今日に戻る'),
            ),
          ),
        ],
      ),
    );
  }

  bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}

class _WeekdayLabel extends StatelessWidget {
  const _WeekdayLabel(this.label);

  final String label;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Center(
      child: Text(
        label,
        style: const TextStyle(
          color: DuePalette.faint,
          fontSize: 9,
          fontWeight: FontWeight.w500,
        ),
      ),
    ),
  );
}

bool isSameCalendarDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;
