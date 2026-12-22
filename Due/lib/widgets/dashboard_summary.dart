import 'package:material_ui/material_ui.dart';

import '../theme/due_theme.dart';

class DashboardSummary extends StatelessWidget {
  const DashboardSummary({
    required this.pendingCount,
    required this.dueWithinDayCount,
    required this.weeklyDeadlineCount,
    required this.completedThisMonthCount,
    required this.completionPercent,
    super.key,
  });

  final int pendingCount;
  final int dueWithinDayCount;
  final int weeklyDeadlineCount;
  final int completedThisMonthCount;
  final int completionPercent;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final columns = constraints.maxWidth >= 750
          ? 3
          : constraints.maxWidth >= 440
          ? 2
          : 1;
      const spacing = 12.0;
      final width =
          (constraints.maxWidth - spacing * (columns - 1)) / columns;
      return Wrap(
        spacing: spacing,
        runSpacing: spacing,
        children: [
          SizedBox(
            width: width,
            child: _SummaryCard(
              icon: Icons.schedule_outlined,
              label: '提出待ち',
              value: '$pendingCount',
              suffix: '件',
              detail: dueWithinDayCount > 0
                  ? '$dueWithinDayCount件が24時間以内'
                  : '24時間以内の締切はありません',
              color: dueWithinDayCount > 0
                  ? DuePalette.warning
                  : DuePalette.primary,
              softColor: dueWithinDayCount > 0
                  ? DuePalette.warningSoft
                  : DuePalette.primarySoft,
              indicator: pendingCount == 0
                  ? 0
                  : dueWithinDayCount / pendingCount,
            ),
          ),
          SizedBox(
            width: width,
            child: _SummaryCard(
              icon: Icons.calendar_today_outlined,
              label: '今週の締切',
              value: '$weeklyDeadlineCount',
              suffix: '件',
              detail: '今週中に提出する課題',
              color: DuePalette.primary,
              softColor: DuePalette.primarySoft,
            ),
          ),
          SizedBox(
            width: width,
            child: _SummaryCard(
              icon: Icons.task_alt_outlined,
              label: '提出済み（今月）',
              value: '$completedThisMonthCount',
              suffix: '件',
              detail: '完了率 $completionPercent%',
              color: DuePalette.success,
              softColor: DuePalette.successSoft,
              progress: completionPercent / 100,
            ),
          ),
        ],
      );
    },
  );
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.suffix,
    required this.detail,
    required this.color,
    required this.softColor,
    this.indicator,
    this.progress,
  });

  final IconData icon;
  final String label;
  final String value;
  final String suffix;
  final String detail;
  final Color color;
  final Color softColor;
  final double? indicator;
  final double? progress;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minHeight: 111),
    padding: const EdgeInsets.fromLTRB(14, 13, 14, 12),
    decoration: BoxDecoration(
      color: DuePalette.surface,
      border: Border.all(color: DuePalette.border),
      borderRadius: BorderRadius.circular(12),
      boxShadow: const [
        BoxShadow(color: Color(0x060f172a), blurRadius: 7, offset: Offset(0, 2)),
      ],
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 15, color: color),
            const SizedBox(width: 7),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: DuePalette.muted,
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            if (indicator != null)
              SizedBox(
                width: 19,
                height: 19,
                child: CircularProgressIndicator(
                  value: indicator!.clamp(0, 1),
                  strokeWidth: 2.2,
                  backgroundColor: softColor,
                  color: color,
                ),
              ),
          ],
        ),
        const SizedBox(height: 9),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              value,
              style: const TextStyle(
                color: DuePalette.text,
                fontSize: 27,
                height: 1,
                fontWeight: FontWeight.w700,
                letterSpacing: -.7,
              ),
            ),
            const SizedBox(width: 5),
            Padding(
              padding: const EdgeInsets.only(bottom: 2),
              child: Text(
                suffix,
                style: const TextStyle(color: DuePalette.muted, fontSize: 11),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (progress != null)
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: progress!.clamp(0, 1),
              minHeight: 4,
              color: color,
              backgroundColor: softColor,
            ),
          ),
        if (progress != null) const SizedBox(height: 5),
        Text(
          detail,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: indicator != null && indicator! > 0 ? color : DuePalette.muted,
            fontSize: 10,
          ),
        ),
      ],
    ),
  );
}
