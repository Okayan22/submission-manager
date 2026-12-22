import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../models/assignment.dart';
import '../services/assignment_controller.dart';
import '../theme/due_theme.dart';

class AssignmentFormDialog extends StatefulWidget {
  const AssignmentFormDialog({
    required this.controller,
    this.assignment,
    super.key,
  });

  final AssignmentController controller;
  final Assignment? assignment;

  @override
  State<AssignmentFormDialog> createState() => _AssignmentFormDialogState();
}

class _AssignmentFormDialogState extends State<AssignmentFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _courseController;
  late DateTime _dueAt;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final existing = widget.assignment;
    _titleController = TextEditingController(text: existing?.title ?? '');
    _courseController = TextEditingController(text: existing?.course ?? '');
    if (existing != null) {
      _dueAt = existing.dueAt;
    } else {
      final tomorrow = DateTime.now().add(const Duration(days: 1));
      _dueAt = DateTime(tomorrow.year, tomorrow.month, tomorrow.day, 23, 59);
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _courseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dateText = DateFormat('y年M月d日（E）', 'ja_JP').format(_dueAt);
    final timeText = DateFormat('HH:mm', 'ja_JP').format(_dueAt);
    final editing = widget.assignment != null;
    return AlertDialog(
      titlePadding: const EdgeInsets.fromLTRB(24, 22, 18, 8),
      contentPadding: const EdgeInsets.fromLTRB(24, 8, 24, 8),
      actionsPadding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
      title: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(editing ? '課題を編集' : '課題を追加'),
                const SizedBox(height: 5),
                const Text(
                  '提出日時を入れると、残り時間が表示されます。',
                  style: TextStyle(
                    color: Color(0xff66758d),
                    fontSize: 11,
                    fontWeight: FontWeight.w400,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: () => Navigator.of(context).pop(),
            tooltip: '閉じる',
            icon: const Icon(Icons.close, size: 19),
          ),
        ],
      ),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const _FieldLabel('課題名'),
                TextFormField(
                  controller: _titleController,
                  autofocus: true,
                  maxLength: 80,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    hintText: '例：数学プリント P.42–50',
                    hintStyle: TextStyle(color: DuePalette.faint),
                    counterText: '',
                  ),
                  validator: (value) => value == null || value.trim().isEmpty
                      ? '課題名を入力してください。'
                      : null,
                ),
                const SizedBox(height: 14),
                const _FieldLabel('授業名', optional: true),
                TextFormField(
                  controller: _courseController,
                  maxLength: 40,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    hintText: '例：数学 I',
                    hintStyle: TextStyle(color: DuePalette.faint),
                    counterText: '',
                  ),
                ),
                const SizedBox(height: 17),
                const _FieldLabel('提出日時'),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 9,
                  runSpacing: 9,
                  children: [
                    OutlinedButton.icon(
                      onPressed: _selectDate,
                      icon: const Icon(Icons.calendar_today_outlined, size: 15),
                      label: Text(dateText),
                    ),
                    OutlinedButton.icon(
                      onPressed: _selectTime,
                      icon: const Icon(Icons.schedule_outlined, size: 16),
                      label: Text(timeText),
                    ),
                  ],
                ),
                const SizedBox(height: 19),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 13,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xfff1f5fc),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'リマインド通知',
                        style: TextStyle(
                          color: Color(0xff7888a0),
                          fontSize: 10,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 14,
                        runSpacing: 6,
                        children: [
                          _ReminderLabel(
                            color: const Color(0xff91b6f7),
                            text: '1日前',
                          ),
                          _ReminderLabel(
                            color: const Color(0xff4e7dd2),
                            text: '5時間前',
                          ),
                          _ReminderLabel(
                            color: const Color(0xff234a8a),
                            text: '1時間前',
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: const Text('キャンセル'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: Text(
            _saving
                ? '保存中…'
                : editing
                ? '保存する'
                : '追加する',
          ),
        ),
      ],
    );
  }

  Future<void> _selectDate() async {
    final now = DateTime.now();
    final selected = await showDatePicker(
      context: context,
      initialDate: _dueAt,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 10),
    );
    if (selected == null) return;
    setState(() {
      _dueAt = DateTime(
        selected.year,
        selected.month,
        selected.day,
        _dueAt.hour,
        _dueAt.minute,
      );
    });
  }

  Future<void> _selectTime() async {
    final selected = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_dueAt),
    );
    if (selected == null) return;
    setState(() {
      _dueAt = DateTime(
        _dueAt.year,
        _dueAt.month,
        _dueAt.day,
        selected.hour,
        selected.minute,
      );
    });
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _saving = true);
    final title = _titleController.text.trim();
    final course = _courseController.text.trim();
    final existing = widget.assignment;
    if (existing == null) {
      await widget.controller.addAssignment(
        title: title,
        course: course,
        dueAt: _dueAt,
      );
    } else {
      await widget.controller.editAssignment(
        assignment: existing,
        title: title,
        course: course,
        dueAt: _dueAt,
      );
    }
    if (mounted) Navigator.of(context).pop();
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.label, {this.optional = false});

  final String label;
  final bool optional;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: RichText(
        text: TextSpan(
          style: const TextStyle(
            color: Color(0xff344767),
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
          children: [
            TextSpan(text: label),
            if (optional)
              const TextSpan(
                text: '  任意',
                style: TextStyle(
                  color: Color(0xff91a0b5),
                  fontWeight: FontWeight.w400,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ReminderLabel extends StatelessWidget {
  const _ReminderLabel({required this.color, required this.text});

  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(
          text,
          style: const TextStyle(color: Color(0xff66758d), fontSize: 10),
        ),
      ],
    );
  }
}
