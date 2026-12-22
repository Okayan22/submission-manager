import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../models/assignment.dart';
import '../theme/due_theme.dart';

class UpcomingTimelinePanel extends StatelessWidget {
  const UpcomingTimelinePanel({
    required this.assignments,
    required this.onAssignmentTap,
    this.compact = false,
    super.key,
  });

  final List<Assignment> assignments;
  final ValueChanged<Assignment> onAssignmentTap;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final upcoming = assignments.where((item) => !item.completed).toList()
      ..sort((a, b) => a.dueAt.compareTo(b.dueAt));
    final visible = upcoming.take(6).toList();
    final content = compact
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _TimelineHeading(count: upcoming.length),
              const SizedBox(height: 8),
              if (visible.isEmpty)
                const _TimelineEmpty()
              else
                for (var index = 0; index < visible.length; index++)
                  _TimelineItem(
                    assignment: visible[index],
                    last: index == visible.length - 1,
                    onTap: () => onAssignmentTap(visible[index]),
                  ),
            ],
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 15, 16, 13),
                child: _TimelineHeading(count: upcoming.length),
              ),
              const Divider(height: 1),
              Expanded(
                child: visible.isEmpty
                    ? const Center(child: _TimelineEmpty())
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(13, 12, 13, 18),
                        itemCount: visible.length,
                        itemBuilder: (context, index) => _TimelineItem(
                          assignment: visible[index],
                          last: index == visible.length - 1,
                          onTap: () => onAssignmentTap(visible[index]),
                        ),
                      ),
              ),
            ],
          );

    if (!compact) return content;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: DuePalette.surface,
        border: Border.all(color: DuePalette.border),
        borderRadius: BorderRadius.circular(12),
      ),
      child: content,
    );
  }
}

class _TimelineHeading extends StatelessWidget {
  const _TimelineHeading({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      const Expanded(
        child: Text(
          '直近のタイムライン',
          style: TextStyle(
            color: DuePalette.text,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      Text(
        '$count件',
        style: const TextStyle(color: DuePalette.muted, fontSize: 9),
      ),
      const SizedBox(width: 2),
      const Icon(Icons.chevron_right, size: 15, color: DuePalette.faint),
    ],
  );
}

class _TimelineItem extends StatelessWidget {
  const _TimelineItem({
    required this.assignment,
    required this.last,
    required this.onTap,
  });

  final Assignment assignment;
  final bool last;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final due = assignment.dueAt;
    final now = DateTime.now();
    final isOverdue = due.isBefore(now);
    final color = isOverdue ? DuePalette.danger : DuePalette.muted;
    final dateLabel = _dateLabel(due, now);
    final timeLabel = DateFormat('HH:mm', 'ja_JP').format(due);
    return SizedBox(
      height: compactHeight(context),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 51,
            child: Padding(
              padding: const EdgeInsets.only(top: 1),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    dateLabel,
                    style: TextStyle(
                      color: isOverdue ? DuePalette.danger : DuePalette.text,
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (dateLabel.contains('（'))
                    Text(
                      DateFormat('（E）', 'ja_JP').format(due),
                      style: const TextStyle(
                        color: DuePalette.faint,
                        fontSize: 8,
                      ),
                    ),
                ],
              ),
            ),
          ),
          SizedBox(
            width: 15,
            child: Column(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  margin: const EdgeInsets.only(top: 4),
                  decoration: BoxDecoration(
                    color: isOverdue ? DuePalette.danger : DuePalette.surface,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: isOverdue ? DuePalette.danger : DuePalette.faint,
                      width: 1.4,
                    ),
                  ),
                ),
                if (!last)
                  Expanded(
                    child: Container(width: 1, color: DuePalette.border),
                  ),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(left: 6, bottom: 12),
              child: InkWell(
                onTap: onTap,
                borderRadius: BorderRadius.circular(6),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(3, 0, 3, 5),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        assignment.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: DuePalette.text,
                          fontSize: 10,
                          height: 1.35,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '$timeLabel · ${assignment.course.trim().isEmpty ? 'その他' : assignment.course.trim()}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: color, fontSize: 8),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  double compactHeight(BuildContext context) =>
      MediaQuery.sizeOf(context).width < 600 ? 62 : 60;

  String _dateLabel(DateTime due, DateTime now) {
    if (due.isBefore(now)) return '期限超過';
    final today = DateTime(now.year, now.month, now.day);
    final dueDate = DateTime(due.year, due.month, due.day);
    final difference = dueDate.difference(today).inDays;
    if (difference == 0) return '今日';
    if (difference == 1) return '明日';
    return DateFormat('M/d', 'ja_JP').format(due);
  }
}

class _TimelineEmpty extends StatelessWidget {
  const _TimelineEmpty();

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.all(14),
    child: Text(
      'これからの締切はありません',
      textAlign: TextAlign.center,
      style: TextStyle(color: DuePalette.faint, fontSize: 10),
    ),
  );
}
