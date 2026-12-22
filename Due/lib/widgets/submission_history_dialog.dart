import 'dart:math' as math;

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../models/assignment.dart';
import '../services/assignment_controller.dart';

Future<void> showSubmissionHistoryDialog(
  BuildContext context,
  AssignmentController controller,
) {
  return showDialog<void>(
    context: context,
    builder: (_) => SubmissionHistoryDialog(controller: controller),
  );
}

class SubmissionHistoryDialog extends StatelessWidget {
  const SubmissionHistoryDialog({required this.controller, super.key});

  final AssignmentController controller;

  @override
  Widget build(BuildContext context) {
    final screenSize = MediaQuery.sizeOf(context);
    final dialogWidth = math.min(screenSize.width - 32, 700.0);
    final dialogHeight = math.min(screenSize.height - 48, 760.0);
    final assignments = controller.completedAssignments;
    final recorded = assignments
        .map(
          (assignment) =>
              (assignment: assignment, at: assignment.submissionRecordedAt),
        )
        .where((item) => item.at != null)
        .toList();
    final onTime = recorded
        .where((item) => !item.at!.isAfter(item.assignment.dueAt))
        .toList();
    final late = recorded
        .where((item) => item.at!.isAfter(item.assignment.dueAt))
        .length;
    final averageEarlyMinutes = onTime.isEmpty
        ? null
        : onTime
                  .map(
                    (item) =>
                        item.assignment.dueAt.difference(item.at!).inMinutes,
                  )
                  .fold<int>(0, (sum, value) => sum + value) ~/
              onTime.length;
    final months = _recentMonths(recorded);
    final byCourse = <String, int>{};
    for (final item in recorded) {
      final course = item.assignment.course.trim().isEmpty
          ? '授業名なし'
          : item.assignment.course.trim();
      byCourse.update(course, (count) => count + 1, ifAbsent: () => 1);
    }
    final courses = byCourse.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return Dialog(
      insetPadding: const EdgeInsets.all(16),
      child: SizedBox(
        width: dialogWidth,
        height: dialogHeight,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 18, 14, 13),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: const Color(0xffeaf2ff),
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: const Icon(
                      Icons.insights_rounded,
                      color: Color(0xff3265d4),
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '提出の記録',
                          style: TextStyle(
                            color: Color(0xff142c4f),
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        SizedBox(height: 3),
                        Text(
                          'これまでの提出ペースを振り返ります',
                          style: TextStyle(
                            color: Color(0xff66758d),
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: '閉じる',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),
            const Divider(height: 1, color: Color(0xffe5ebf4)),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(22, 19, 22, 22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        _SummaryTile(
                          label: '提出した課題',
                          value: '${recorded.length}件',
                          icon: Icons.check_circle_outline_rounded,
                        ),
                        _SummaryTile(
                          label: '期限前の平均',
                          value: _formatAverage(averageEarlyMinutes),
                          icon: Icons.timelapse_rounded,
                        ),
                        _SummaryTile(
                          label: '提出遅れ',
                          value: '$late件',
                          icon: Icons.schedule_rounded,
                          accent: late > 0,
                        ),
                      ],
                    ),
                    const SizedBox(height: 21),
                    _SectionTitle(title: '月ごとの提出数', detail: '直近6か月'),
                    const SizedBox(height: 10),
                    _MonthlyChart(months: months),
                    const SizedBox(height: 22),
                    _SectionTitle(
                      title: '教科ごとの提出数',
                      detail: '${courses.length}教科',
                    ),
                    const SizedBox(height: 10),
                    if (courses.isEmpty)
                      const _EmptyHistory()
                    else
                      _CourseBreakdown(courses: courses),
                    const SizedBox(height: 14),
                    Text(
                      '集計は保存中の提出済み課題が対象です。保存件数を減らすと、古い記録は集計からも外れます。',
                      style: TextStyle(
                        color: Color(0xff8796ad),
                        fontSize: 10,
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<_MonthCount> _recentMonths(
    List<({Assignment assignment, DateTime? at})> records,
  ) {
    final now = DateTime.now();
    return [
      for (var monthsAgo = 5; monthsAgo >= 0; monthsAgo--)
        () {
          final date = DateTime(now.year, now.month - monthsAgo, 1);
          final count = records.where((item) {
            final at = item.at!;
            return at.year == date.year && at.month == date.month;
          }).length;
          return _MonthCount(DateFormat('M月', 'ja_JP').format(date), count);
        }(),
    ];
  }

  String _formatAverage(int? minutes) {
    if (minutes == null) return '—';
    if (minutes == 0) return '締切ぴったり';
    final days = minutes ~/ 1440;
    final hours = (minutes % 1440) ~/ 60;
    final remainingMinutes = minutes % 60;
    if (days > 0) return '$days日$hours時間前';
    if (hours > 0) return '$hours時間$remainingMinutes分前';
    return '$remainingMinutes分前';
  }
}

class _SummaryTile extends StatelessWidget {
  const _SummaryTile({
    required this.label,
    required this.value,
    required this.icon,
    this.accent = false,
  });

  final String label;
  final String value;
  final IconData icon;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    final color = accent ? const Color(0xffbd5b4e) : const Color(0xff3265d4);
    return Container(
      width: 175,
      padding: const EdgeInsets.fromLTRB(13, 12, 13, 13),
      decoration: BoxDecoration(
        color: accent ? const Color(0xfffff5f3) : const Color(0xfff3f7fe),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: accent ? const Color(0xfff4ddd8) : const Color(0xffe2ebf8),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 15, color: color),
              const SizedBox(width: 6),
              Text(
                label,
                style: const TextStyle(color: Color(0xff66758d), fontSize: 10),
              ),
            ],
          ),
          const SizedBox(height: 7),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: color,
              fontSize: 19,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title, required this.detail});

  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              color: Color(0xff142c4f),
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        Text(
          detail,
          style: const TextStyle(color: Color(0xff8796ad), fontSize: 10),
        ),
      ],
    );
  }
}

class _MonthlyChart extends StatelessWidget {
  const _MonthlyChart({required this.months});

  final List<_MonthCount> months;

  @override
  Widget build(BuildContext context) {
    final maximum = months.fold<int>(
      0,
      (max, month) => max > month.count ? max : month.count,
    );
    return Container(
      height: 174,
      padding: const EdgeInsets.fromLTRB(15, 13, 15, 9),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: const Color(0xffe5ebf4)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final month in months)
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text(
                    '${month.count}',
                    style: const TextStyle(
                      color: Color(0xff66758d),
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    height: maximum == 0 ? 4 : 8 + 92 * month.count / maximum,
                    width: 25,
                    decoration: BoxDecoration(
                      color: month.count == 0
                          ? const Color(0xffdfe8f5)
                          : const Color(0xff4d79cf),
                      borderRadius: BorderRadius.circular(7),
                    ),
                  ),
                  const SizedBox(height: 7),
                  Text(
                    month.label,
                    style: const TextStyle(
                      color: Color(0xff8796ad),
                      fontSize: 9,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _CourseBreakdown extends StatelessWidget {
  const _CourseBreakdown({required this.courses});

  final List<MapEntry<String, int>> courses;

  @override
  Widget build(BuildContext context) {
    final maximum = courses.first.value;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: const Color(0xffe5ebf4)),
      ),
      child: Column(
        children: [
          for (var index = 0; index < courses.length; index++) ...[
            if (index > 0) const Divider(height: 1, color: Color(0xffedf1f7)),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 11),
              child: Row(
                children: [
                  Expanded(
                    flex: 4,
                    child: Text(
                      courses[index].key,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xff344767),
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 5,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(5),
                      child: LinearProgressIndicator(
                        value: courses[index].value / maximum,
                        minHeight: 6,
                        color: const Color(0xff4d79cf),
                        backgroundColor: const Color(0xffe9eff8),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(
                    width: 32,
                    child: Text(
                      '${courses[index].value}件',
                      textAlign: TextAlign.right,
                      style: const TextStyle(
                        color: Color(0xff66758d),
                        fontSize: 10,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _EmptyHistory extends StatelessWidget {
  const _EmptyHistory();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xfff3f7fe),
        borderRadius: BorderRadius.circular(14),
      ),
      child: const Text(
        '課題を「提出済み」にすると、ここに教科ごとの記録がたまります。',
        textAlign: TextAlign.center,
        style: TextStyle(color: Color(0xff66758d), fontSize: 11, height: 1.6),
      ),
    );
  }
}

class _MonthCount {
  const _MonthCount(this.label, this.count);

  final String label;
  final int count;
}
