import 'dart:math';

/// A single piece of work and its due date.
///
/// Times are kept as local [DateTime] values in the app and converted to UTC
/// when they are sent to the REST server.
class Assignment {
  const Assignment({
    required this.id,
    required this.title,
    required this.course,
    required this.dueAt,
    required this.completed,
    this.completedAt,
    required this.deleted,
    required this.updatedAt,
  });

  final String id;
  final String title;
  final String course;
  final DateTime dueAt;
  final bool completed;
  final DateTime? completedAt;
  final bool deleted;
  final DateTime updatedAt;

  /// Uses the last update as a best-effort time for older completed records.
  DateTime? get submissionRecordedAt =>
      completed ? completedAt ?? updatedAt : null;

  Assignment copyWith({
    String? title,
    String? course,
    DateTime? dueAt,
    bool? completed,
    DateTime? completedAt,
    bool clearCompletedAt = false,
    bool? deleted,
    DateTime? updatedAt,
  }) {
    return Assignment(
      id: id,
      title: title ?? this.title,
      course: course ?? this.course,
      dueAt: dueAt ?? this.dueAt,
      completed: completed ?? this.completed,
      completedAt: clearCompletedAt ? null : completedAt ?? this.completedAt,
      deleted: deleted ?? this.deleted,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, Object?> toLocalJson() => {
    'id': id,
    'title': title,
    'course': course,
    'due_at': dueAt.toUtc().toIso8601String(),
    'completed': completed,
    'completed_at': completedAt?.toUtc().toIso8601String(),
    'is_deleted': deleted,
    'updated_at': updatedAt.toUtc().toIso8601String(),
  };

  Map<String, Object?> toRestJson() => {
    'id': id,
    'title': title,
    'subject': course,
    'deadline': dueAt.toUtc().toIso8601String(),
    'is_completed': completed,
    'updated_at': updatedAt.toUtc().toIso8601String(),
  };

  factory Assignment.fromJson(Map<String, dynamic> json) {
    final due = DateTime.parse(json['due_at'] as String).toLocal();
    final updated = json['updated_at'] == null
        ? due
        : DateTime.parse(json['updated_at'] as String).toLocal();
    final completed = (json['completed'] as bool?) ?? false;
    final completedAt = json['completed_at'] == null
        ? null
        : DateTime.parse(json['completed_at'] as String).toLocal();
    return Assignment(
      id: json['id'] as String,
      title: json['title'] as String,
      course: (json['course'] as String?) ?? '',
      dueAt: due,
      completed: completed,
      completedAt: completed ? completedAt ?? updated : null,
      deleted: (json['is_deleted'] as bool?) ?? false,
      updatedAt: updated,
    );
  }

  factory Assignment.fromRestJson(
    Map<String, dynamic> json, {
    Assignment? previous,
  }) {
    final due = DateTime.parse(json['deadline'] as String).toLocal();
    final updated = DateTime.parse(json['updated_at'] as String).toLocal();
    final completed = json['is_completed'] as bool? ?? false;
    return Assignment(
      id: json['id'] as String,
      title: json['title'] as String,
      course: json['subject'] as String? ?? '',
      dueAt: due,
      completed: completed,
      // The API schema has no completed_at. Preserve a known local value when
      // possible; otherwise the server's update time is the best available.
      completedAt: completed ? previous?.completedAt ?? updated : null,
      deleted: false,
      updatedAt: updated,
    );
  }

  static Assignment create({
    required String title,
    required String course,
    required DateTime dueAt,
  }) {
    final now = DateTime.now();
    return Assignment(
      id: _createUuid(),
      title: title.trim(),
      course: course.trim(),
      dueAt: dueAt,
      completed: false,
      completedAt: null,
      deleted: false,
      updatedAt: now,
    );
  }

  static String _createUuid() {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    final hex = bytes
        .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
        .join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
        '${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
  }
}
