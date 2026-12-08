import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../models/assignment.dart';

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
    final isLate = !assignment.completed && assignment.dueAt.isBefore(now);
    final compact = MediaQuery.sizeOf(context).width < 580;
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(
        compact ? 17 : 23,
        19,
        compact ? 17 : 23,
        15,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: const Color(0xffe0e8f3)),
        borderRadius: BorderRadius.circular(17),
        boxShadow: const [
          BoxShadow(
            color: Color(0x081e3a62),
            blurRadius: 13,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final isNarrow = constraints.maxWidth < 490;
              final details = _AssignmentDetails(assignment: assignment);
              final countdown = _Countdown(
                assignment: assignment,
                isLate: isLate,
                now: now,
              );
              if (isNarrow) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [details, const SizedBox(height: 12), countdown],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: details),
                  const SizedBox(width: 20),
                  countdown,
                ],
              );
            },
          ),
          if (!assignment.completed) ...[
            const SizedBox(height: 19),
            _ReminderSteps(dueAt: assignment.dueAt, now: now),
          ],
          const SizedBox(height: 15),
          const Divider(height: 1, color: Color(0xffe7edf5)),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    Icon(
                      assignment.completed
                          ? Icons.check_circle_outline
                          : Icons.notifications_none,
                      size: 14,
                      color: assignment.completed
                          ? const Color(0xff3265d4)
                          : const Color(0xff8796ad),
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        assignment.completed ? '提出済み' : '通知  1日前・5時間前・1時間前',
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: assignment.completed
                              ? const Color(0xff3265d4)
                              : const Color(0xff8796ad),
                          fontSize: 10,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              TextButton.icon(
                onPressed: onComplete,
                icon: Icon(
                  assignment.completed
                      ? Icons.undo_rounded
                      : Icons.check_rounded,
                  size: 16,
                ),
                label: Text(assignment.completed ? '未提出に戻す' : '提出済みにする'),
                style: TextButton.styleFrom(
                  foregroundColor: const Color(0xff526680),
                  textStyle: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                  ),
                  visualDensity: VisualDensity.compact,
                ),
              ),
              PopupMenuButton<String>(
                tooltip: '課題の操作',
                icon: const Icon(
                  Icons.more_horiz,
                  size: 20,
                  color: Color(0xff8492a7),
                ),
                onSelected: (value) {
                  if (value == 'edit') onEdit();
                  if (value == 'delete') onDelete();
                },
                itemBuilder: (context) => const [
                  PopupMenuItem(value: 'edit', child: Text('編集')),
                  PopupMenuItem(value: 'delete', child: Text('削除')),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AssignmentDetails extends StatelessWidget {
  const _AssignmentDetails({required this.assignment});

  final Assignment assignment;

  @override
  Widget build(BuildContext context) {
    final date = DateFormat(
      'y年M月d日（E） HH:mm',
      'ja_JP',
    ).format(assignment.dueAt);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (assignment.course.isNotEmpty) ...[
          Text(
            assignment.course,
            style: const TextStyle(
              color: Color(0xff7889a2),
              fontSize: 11,
              letterSpacing: .2,
            ),
          ),
          const SizedBox(height: 6),
        ],
        Text(
          assignment.title,
          style: TextStyle(
            color: const Color(0xff142c4f),
            fontSize: 16,
            fontWeight: FontWeight.w600,
            height: 1.45,
            letterSpacing: -.3,
            decoration: assignment.completed
                ? TextDecoration.lineThrough
                : null,
            decorationColor: const Color(0xffb7c7dd),
          ),
        ),
        const SizedBox(height: 9),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.calendar_today_outlined,
              size: 13,
              color: Color(0xff94a3b8),
            ),
            const SizedBox(width: 7),
            Flexible(
              child: Text(
                date,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Color(0xff64758f), fontSize: 11),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _Countdown extends StatelessWidget {
  const _Countdown({
    required this.assignment,
    required this.isLate,
    required this.now,
  });

  final Assignment assignment;
  final bool isLate;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final remaining = assignment.dueAt.difference(now);
    final urgent =
        remaining <= const Duration(hours: 5) && remaining > Duration.zero;
    final text = assignment.completed
        ? '提出済み'
        : isLate
        ? '締切を過ぎています'
        : _remainingLabel(remaining);
    final color = isLate
        ? const Color(0xffc7465a)
        : urgent
        ? const Color(0xffdd8b42)
        : const Color(0xff244f9f);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text(
          assignment.completed || isLate ? 'STATUS' : 'TIME LEFT',
          style: const TextStyle(
            color: Color(0xff8796ad),
            fontSize: 9,
            letterSpacing: 1,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          text,
          textAlign: TextAlign.right,
          style: TextStyle(
            color: assignment.completed ? const Color(0xff3265d4) : color,
            fontSize: 17,
            fontWeight: FontWeight.w600,
            letterSpacing: -.45,
          ),
        ),
      ],
    );
  }

  String _remainingLabel(Duration remaining) {
    final minutes = remaining.inMinutes;
    final days = minutes ~/ 1440;
    final hours = (minutes % 1440) ~/ 60;
    final rest = minutes % 60;
    if (days > 0) return 'あと $days日 $hours時間';
    if (hours > 0) return 'あと $hours時間 $rest分';
    return 'あと ${rest < 1 ? 1 : rest}分';
  }
}

class _ReminderSteps extends StatelessWidget {
  const _ReminderSteps({required this.dueAt, required this.now});

  final DateTime dueAt;
  final DateTime now;

  static const _offsets = <Duration>[
    Duration(hours: 24),
    Duration(hours: 5),
    Duration(hours: 1),
  ];
  static const _labels = <String>['1日前', '5時間前', '1時間前'];

  @override
  Widget build(BuildContext context) {
    final passed = _offsets
        .map((offset) => !now.isBefore(dueAt.subtract(offset)))
        .toList();
    var next = passed.indexWhere((hasPassed) => !hasPassed);
    if (next == -1 && now.isBefore(dueAt)) next = 2;

    return LayoutBuilder(
      builder: (context, constraints) => SizedBox(
        height: 34,
        child: Stack(
          children: [
            Positioned(
              top: 4,
              left: constraints.maxWidth / 6,
              right: constraints.maxWidth / 6,
              child: Row(
                children: [
                  Expanded(child: _line(passed[0])),
                  Expanded(child: _line(passed[1])),
                ],
              ),
            ),
            Row(
              children: [
                for (var index = 0; index < _labels.length; index++)
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _dot(passed[index], index == next),
                        const SizedBox(height: 7),
                        Text(
                          _labels[index],
                          style: TextStyle(
                            color: passed[index]
                                ? const Color(0xff3265d4)
                                : index == next
                                ? const Color(0xff526680)
                                : const Color(0xffc7d2e2),
                            fontSize: 9,
                            fontWeight: index == next
                                ? FontWeight.w600
                                : FontWeight.w400,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _line(bool completed) => Container(
    height: 1,
    color: completed ? const Color(0xffc3d7f5) : const Color(0xffe2eaf5),
  );

  Widget _dot(bool completed, bool next) {
    final color = completed
        ? const Color(0xff3265d4)
        : next
        ? const Color(0xff4e7dd2)
        : Colors.white;
    return Container(
      width: 9,
      height: 9,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(
          color: completed
              ? const Color(0xff3265d4)
              : next
              ? const Color(0xff4e7dd2)
              : const Color(0xffd1dcec),
          width: 1.5,
        ),
        boxShadow: completed
            ? const [
                BoxShadow(
                  color: Color(0x2478a587),
                  blurRadius: 0,
                  spreadRadius: 3,
                ),
              ]
            : next
            ? const [
                BoxShadow(
                  color: Color(0x24d9a675),
                  blurRadius: 0,
                  spreadRadius: 3,
                ),
              ]
            : null,
      ),
    );
  }
}
