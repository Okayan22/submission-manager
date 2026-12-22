import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../models/assignment.dart';
import '../theme/due_theme.dart';

class AssignmentCard extends StatelessWidget {
  const AssignmentCard({
    required this.assignment,
    required this.onEdit,
    required this.onComplete,
    required this.onDelete,
    super.key,
  });

  final Assignment assignment;
  final VoidCallback onEdit;
  final VoidCallback onComplete;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final remaining = assignment.dueAt.difference(now);
    final isOverdue = !assignment.completed && remaining.isNegative;
    final dueSoon =
        !assignment.completed &&
        !isOverdue &&
        remaining <= const Duration(hours: 24);
    final accent = isOverdue
        ? DuePalette.danger
        : dueSoon
        ? DuePalette.warning
        : Colors.transparent;

    return LayoutBuilder(
      builder: (context, constraints) {
        final narrow = constraints.maxWidth < 540;
        return Stack(
          children: [
            Container(
              width: double.infinity,
              padding: EdgeInsets.fromLTRB(narrow ? 10 : 13, 11, 8, 11),
              decoration: BoxDecoration(
                color: DuePalette.surface,
                border: Border.all(color: DuePalette.border),
                borderRadius: BorderRadius.circular(10),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x050f172a),
                    blurRadius: 5,
                    offset: Offset(0, 1),
                  ),
                ],
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  SizedBox(
                    width: 30,
                    child: IconButton(
                      tooltip: assignment.completed ? '未提出に戻す' : '提出済みにする',
                      visualDensity: VisualDensity.compact,
                      onPressed: onComplete,
                      icon: Icon(
                        assignment.completed
                            ? Icons.check_circle
                            : Icons.circle_outlined,
                        size: 19,
                        color: assignment.completed
                            ? DuePalette.success
                            : DuePalette.faint,
                      ),
                    ),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: InkWell(
                      onTap: onEdit,
                      borderRadius: BorderRadius.circular(5),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 1),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              assignment.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: assignment.completed
                                    ? DuePalette.muted
                                    : DuePalette.text,
                                fontSize: 12,
                                height: 1.4,
                                fontWeight: FontWeight.w600,
                                decoration: assignment.completed
                                    ? TextDecoration.lineThrough
                                    : null,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 6,
                              runSpacing: 5,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                _StatusPill(
                                  label: assignment.completed
                                      ? '完了'
                                      : isOverdue
                                      ? '期限超過'
                                      : dueSoon
                                      ? '締切間近'
                                      : '提出待ち',
                                  color: assignment.completed
                                      ? DuePalette.success
                                      : isOverdue
                                      ? DuePalette.danger
                                      : dueSoon
                                      ? DuePalette.warning
                                      : DuePalette.muted,
                                  background: assignment.completed
                                      ? DuePalette.successSoft
                                      : isOverdue
                                      ? DuePalette.dangerSoft
                                      : dueSoon
                                      ? DuePalette.warningSoft
                                      : DuePalette.background,
                                ),
                                _StatusPill(
                                  label: assignment.course.trim().isEmpty
                                      ? 'その他'
                                      : assignment.course.trim(),
                                  color: DuePalette.primary,
                                  background: DuePalette.primarySoft,
                                  icon: Icons.sell_outlined,
                                ),
                                _DueLabel(
                                  assignment: assignment,
                                  isOverdue: isOverdue,
                                  dueSoon: dueSoon,
                                  narrow: narrow,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 5),
                  PopupMenuButton<String>(
                    tooltip: '課題の操作',
                    onSelected: (value) {
                      if (value == 'edit') onEdit();
                      if (value == 'delete') onDelete();
                    },
                    icon: const Icon(
                      Icons.more_horiz,
                      size: 19,
                      color: DuePalette.muted,
                    ),
                    itemBuilder: (context) => const [
                      PopupMenuItem(value: 'edit', child: Text('編集')),
                      PopupMenuItem(value: 'delete', child: Text('削除')),
                    ],
                  ),
                ],
              ),
            ),
            if (accent != Colors.transparent)
              Positioned(
                left: 0,
                top: 9,
                bottom: 9,
                child: Container(
                  width: 3,
                  decoration: BoxDecoration(
                    color: accent,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({
    required this.label,
    required this.color,
    required this.background,
    this.icon,
  });

  final String label;
  final Color color;
  final Color background;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(maxWidth: 150),
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
    decoration: BoxDecoration(
      color: background,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[
          Icon(icon, size: 10, color: color),
          const SizedBox(width: 3),
        ],
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: color,
              fontSize: 9,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    ),
  );
}

class _DueLabel extends StatelessWidget {
  const _DueLabel({
    required this.assignment,
    required this.isOverdue,
    required this.dueSoon,
    required this.narrow,
  });

  final Assignment assignment;
  final bool isOverdue;
  final bool dueSoon;
  final bool narrow;

  @override
  Widget build(BuildContext context) {
    final due = DateFormat(
      narrow ? 'M/d HH:mm' : 'M/d（E） HH:mm',
      'ja_JP',
    ).format(assignment.dueAt);
    final remaining = assignment.dueAt.difference(DateTime.now());
    final color = assignment.completed
        ? DuePalette.muted
        : isOverdue
        ? DuePalette.danger
        : dueSoon
        ? DuePalette.warning
        : DuePalette.muted;
    final remainingLabel = assignment.completed
        ? '提出済み'
        : isOverdue
        ? '期限を過ぎています'
        : _formatRemaining(remaining);
    return Wrap(
      spacing: 5,
      runSpacing: 3,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Icon(Icons.calendar_today_outlined, size: 11, color: color),
        ConstrainedBox(
          constraints: BoxConstraints(maxWidth: narrow ? 105 : 142),
          child: Text(
            due,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: color, fontSize: 9, height: 1.2),
          ),
        ),
        Text(
          '· $remainingLabel',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(color: color, fontSize: 9, height: 1.2),
        ),
      ],
    );
  }

  String _formatRemaining(Duration remaining) {
    final days = remaining.inDays;
    if (days > 0) {
      final hours = remaining.inHours % 24;
      return hours == 0 ? '残り$days日' : '残り$days日$hours時間';
    }
    final hours = remaining.inHours;
    if (hours > 0) return '残り$hours時間${remaining.inMinutes % 60}分';
    return '残り${remaining.inMinutes < 1 ? 1 : remaining.inMinutes}分';
  }
}
