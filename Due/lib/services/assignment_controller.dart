import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/assignment.dart';
import 'notification_service.dart';
import 'rest_client.dart';

/// Keeps Due local-first. REST operations run in the background and never
/// prevent the locally stored assignment list from being used.
class AssignmentController extends ChangeNotifier {
  AssignmentController(this._notifications);

  static const _guestUserKey = 'guest';
  static const _notificationPreferenceKey = 'noko.notifications.enabled';
  static const _serverUrlPreferenceKey = 'pace.sync.server_url';
  static const _apiKeyPreferenceKey = 'pace.sync.api_key';
  static const _pendingPreferenceKey = 'pace.sync.pending';
  static const int keepAllCompleted = 0;
  static const List<int> completedRetentionOptions = [25, 50, 100, 300, 0];

  final NotificationService _notifications;
  final SharedPreferencesAsync _preferences = SharedPreferencesAsync();

  List<Assignment> _assignments = [];
  bool _notificationsEnabled = false;
  bool _waitingForNotificationSettings = false;
  int _completedRetentionLimit = keepAllCompleted;
  bool _isSyncing = false;
  bool _hasPendingLocalSync = false;
  String _serverUrl = '';
  String _apiKey = '';
  String _syncMessage = 'ローカル保存のみ';
  Future<void> _operationQueue = Future<void>.value();
  Future<void> _localWriteBarrier = Future<void>.value();
  int _activeSyncJobs = 0;
  int _localMutationVersion = 0;
  final Map<String, int> _assignmentMutationVersions = {};

  List<Assignment> get assignments => List.unmodifiable(_assignments);
  bool get notificationsEnabled => _notificationsEnabled;
  int get completedRetentionLimit => _completedRetentionLimit;
  bool get isSyncing => _isSyncing;
  bool get hasRestSyncConfigured => _serverUrl.isNotEmpty;
  String get serverUrl => _serverUrl;
  String get apiKey => _apiKey;
  String get syncMessage => _syncMessage;

  List<Assignment> get pendingAssignments =>
      _assignments
          .where((assignment) => !assignment.deleted && !assignment.completed)
          .toList()
        ..sort((a, b) => a.dueAt.compareTo(b.dueAt));

  List<Assignment> get completedAssignments =>
      _assignments
          .where((assignment) => !assignment.deleted && assignment.completed)
          .toList()
        ..sort(
          (a, b) => (b.submissionRecordedAt ?? b.updatedAt).compareTo(
            a.submissionRecordedAt ?? a.updatedAt,
          ),
        );

  Future<void> initialize() async {
    _notificationsEnabled =
        await _preferences.getBool(_notificationPreferenceKey) ?? false;
    _serverUrl = await _preferences.getString(_serverUrlPreferenceKey) ?? '';
    _apiKey = await _preferences.getString(_apiKeyPreferenceKey) ?? '';
    _hasPendingLocalSync =
        await _preferences.getBool(_pendingPreferenceKey) ?? false;
    _completedRetentionLimit =
        await _preferences.getInt(_retentionKey(null)) ?? keepAllCompleted;
    _assignments = await _loadAndMigrateLocalAssignments();
    _syncMessage = _serverUrl.isEmpty
        ? 'ローカル保存のみ'
        : _hasPendingLocalSync
        ? 'オフライン（未同期）'
        : '同期中…';

    await refreshNotificationPermission();
    await _scheduleAll();
    notifyListeners();

    // Do not delay the first screen while Tailscale or the server is starting.
    if (_serverUrl.isNotEmpty) unawaited(syncNow());
  }

  Future<void> saveServerSettings({
    required String serverUrl,
    required String apiKey,
  }) async {
    final trimmedUrl = serverUrl.trim().replaceFirst(RegExp(r'/+$'), '');
    if (trimmedUrl.isNotEmpty) {
      final uri = Uri.tryParse(trimmedUrl);
      final validScheme = kIsWeb
          ? uri?.scheme == 'https'
          : uri?.scheme == 'http' || uri?.scheme == 'https';
      if (uri == null ||
          !validScheme ||
          uri.host.isEmpty ||
          uri.userInfo.isNotEmpty ||
          uri.hasQuery ||
          uri.hasFragment) {
        throw const FormatException('サーバーURLの形式を確認してください。');
      }
    }

    _serverUrl = trimmedUrl;
    _apiKey = apiKey.trim();
    await _preferences.setString(_serverUrlPreferenceKey, _serverUrl);
    if (_apiKey.isEmpty) {
      await _preferences.remove(_apiKeyPreferenceKey);
    } else {
      await _preferences.setString(_apiKeyPreferenceKey, _apiKey);
    }
    if (_serverUrl.isEmpty) {
      _syncMessage = 'ローカル保存のみ';
    } else {
      _syncMessage = '同期中…';
    }
    notifyListeners();
    if (_serverUrl.isNotEmpty) unawaited(syncNow());
  }

  Future<void> addAssignment({
    required String title,
    required String course,
    required DateTime dueAt,
  }) async {
    final assignment = Assignment.create(
      title: title,
      course: course,
      dueAt: dueAt,
    );
    _assignments = [..._assignments, assignment];
    await _saveMutations([assignment]);
  }

  Future<void> editAssignment({
    required Assignment assignment,
    required String title,
    required String course,
    required DateTime dueAt,
  }) async {
    final updated = assignment.copyWith(
      title: title.trim(),
      course: course.trim(),
      dueAt: dueAt,
      updatedAt: DateTime.now(),
    );
    _replace(updated);
    await _saveMutations([updated]);
  }

  Future<void> setCompleted(Assignment assignment, bool completed) async {
    final now = DateTime.now();
    final updated = assignment.copyWith(
      completed: completed,
      completedAt: completed ? now : null,
      clearCompletedAt: !completed,
      updatedAt: now,
    );
    _replace(updated);
    final mutations = [updated, if (completed) ..._trimCompletedAssignments()];
    await _saveMutations(mutations);
  }

  Future<void> deleteAssignment(Assignment assignment) async {
    final updated = assignment.copyWith(
      deleted: true,
      updatedAt: DateTime.now(),
    );
    _replace(updated);
    await _saveMutations([updated]);
  }

  Future<void> setCompletedRetentionLimit(int limit) async {
    if (!completedRetentionOptions.contains(limit)) return;
    _completedRetentionLimit = limit;
    if (limit == keepAllCompleted) {
      await _preferences.remove(_retentionKey(null));
    } else {
      await _preferences.setInt(_retentionKey(null), limit);
    }
    final removed = _trimCompletedAssignments();
    if (removed.isEmpty) {
      notifyListeners();
      return;
    }
    await _saveMutations(removed);
  }

  Future<int> deleteAllCompletedAssignments() async {
    final completed = completedAssignments;
    if (completed.isEmpty) return 0;

    final now = DateTime.now();
    final deleted = [
      for (final assignment in completed)
        assignment.copyWith(deleted: true, updatedAt: now),
    ];
    final byId = {for (final assignment in deleted) assignment.id: assignment};
    _assignments = [
      for (final assignment in _assignments) byId[assignment.id] ?? assignment,
    ];
    await _saveMutations(deleted);
    return deleted.length;
  }

  Future<bool> enableNotifications() async {
    final granted = await _notifications.requestPermission();
    _notificationsEnabled = granted;
    await _preferences.setBool(_notificationPreferenceKey, granted);
    if (granted) {
      await _scheduleAll();
    } else {
      await _notifications.cancelAll();
    }
    notifyListeners();
    return granted;
  }

  Future<bool> openNotificationSettings() async {
    _waitingForNotificationSettings = true;
    final opened = await _notifications.openNotificationSettings();
    if (!opened) _waitingForNotificationSettings = false;
    return opened;
  }

  Future<void> refreshNotificationPermission() async {
    final permissionGranted = await _notifications.areNotificationsEnabled();
    if (permissionGranted == null) return;

    final shouldEnable =
        permissionGranted &&
        (_notificationsEnabled || _waitingForNotificationSettings);
    _waitingForNotificationSettings = false;
    if (shouldEnable == _notificationsEnabled) return;

    _notificationsEnabled = shouldEnable;
    await _preferences.setBool(_notificationPreferenceKey, shouldEnable);
    if (shouldEnable) {
      await _scheduleAll();
    } else {
      await _notifications.cancelAll();
    }
    notifyListeners();
  }

  Future<void> disableNotifications() async {
    _notificationsEnabled = false;
    await _preferences.setBool(_notificationPreferenceKey, false);
    await _notifications.cancelAll();
    notifyListeners();
  }

  /// Manual refresh and startup both GET from the server. If there are local
  /// changes waiting to upload, POST them first so a stale GET cannot erase
  /// offline work.
  Future<void> syncNow() async {
    if (_serverUrl.isEmpty) {
      _syncMessage = 'ローカル保存のみ';
      notifyListeners();
      return;
    }
    _beginSyncActivity();
    _syncMessage = '同期中…';
    notifyListeners();
    try {
      await _enqueue(_synchronize);
    } catch (_) {
      _syncMessage = 'オフライン（未同期）';
    } finally {
      _endSyncActivity();
      notifyListeners();
    }
  }

  Future<void> _synchronize() async {
    if (_serverUrl.isEmpty) return;
    final serverUrl = _serverUrl;
    final apiKey = _apiKey;
    await _localWriteBarrier;
    final mutationVersionAtStart = _localMutationVersion;
    if (_hasPendingLocalSync) {
      await _postCurrentAssignments(serverUrl: serverUrl, apiKey: apiKey);
    }

    final response = await sendRestRequest(
      Uri.parse('$serverUrl/tasks'),
      method: 'GET',
      apiKey: apiKey,
    );
    if (_serverUrl != serverUrl) return;
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw StateError('GET /tasks returned ${response.statusCode}');
    }
    final decoded = jsonDecode(response.body);
    if (decoded is! List) throw const FormatException('Expected a JSON array');
    final previousById = {for (final item in _assignments) item.id: item};
    final remoteAssignments = decoded.map((row) {
      if (row is! Map) throw const FormatException('Invalid task row');
      final json = Map<String, dynamic>.from(row);
      return Assignment.fromRestJson(
        json,
        previous: previousById[json['id'] as String?],
      );
    }).toList();

    // If the user changed anything while GET was in flight, preserve those
    // newer local edits while still accepting unrelated server-side records.
    await _localWriteBarrier;
    if (_serverUrl != serverUrl) return;
    final remoteById = {
      for (final assignment in remoteAssignments) assignment.id: assignment,
    };
    var changedDuringGet = false;
    for (final local in _assignments) {
      final changedAfterStart =
          (_assignmentMutationVersions[local.id] ?? 0) > mutationVersionAtStart;
      if (changedAfterStart) {
        remoteById[local.id] = local;
        changedDuringGet = true;
      }
    }
    if (changedDuringGet) {
      _assignments = remoteById.values.toList();
      _hasPendingLocalSync = true;
      await _queueAssignmentCacheWrite(_assignments, persistPending: true);
      await _scheduleAll();
      await _postCurrentAssignments(serverUrl: serverUrl, apiKey: apiKey);
      _syncMessage = _hasPendingLocalSync ? 'オフライン（未同期）' : '同期済み';
      return;
    }

    _assignments = remoteAssignments;
    await _queueAssignmentCacheWrite(_assignments);
    await _scheduleAll();
    _syncMessage = _hasPendingLocalSync ? 'オフライン（未同期）' : '同期済み';
  }

  Future<void> _postCurrentAssignments({
    String? serverUrl,
    String? apiKey,
  }) async {
    final targetUrl = serverUrl ?? _serverUrl;
    final targetApiKey = apiKey ?? _apiKey;
    final versionAtStart = _localMutationVersion;
    final payload = jsonEncode(
      _assignments
          .where((assignment) => !assignment.deleted)
          .map((assignment) => assignment.toRestJson())
          .toList(),
    );
    final response = await sendRestRequest(
      Uri.parse('$targetUrl/tasks'),
      method: 'POST',
      body: payload,
      apiKey: targetApiKey,
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw StateError('POST /tasks returned ${response.statusCode}');
    }
    _hasPendingLocalSync = _localMutationVersion != versionAtStart;
    await _persistPendingFlag();
  }

  Future<void> _enqueue(Future<void> Function() operation) {
    final next = _operationQueue.then((_) => operation());
    _operationQueue = next.then<void>((_) {}, onError: (Object _) {});
    return next;
  }

  Future<void> _saveMutations(List<Assignment> mutations) async {
    _localMutationVersion++;
    for (final mutation in mutations) {
      _assignmentMutationVersions[mutation.id] = _localMutationVersion;
    }
    final shouldSync = _serverUrl.isNotEmpty && mutations.isNotEmpty;
    if (shouldSync) _hasPendingLocalSync = true;
    await _queueAssignmentCacheWrite(_assignments, persistPending: shouldSync);
    if (shouldSync) {
      _syncMessage = 'オフライン（未同期）';
      unawaited(_postAfterMutation());
    } else if (_serverUrl.isEmpty) {
      _syncMessage = 'ローカル保存のみ';
    }
    await _scheduleAll();
    notifyListeners();
  }

  Future<void> _postAfterMutation() async {
    if (_serverUrl.isEmpty) return;
    _beginSyncActivity();
    _syncMessage = '同期中…';
    notifyListeners();
    try {
      await _enqueue(_postCurrentAssignments);
      _syncMessage = _hasPendingLocalSync ? 'オフライン（未同期）' : '同期済み';
    } catch (_) {
      _hasPendingLocalSync = true;
      await _persistPendingFlag();
      _syncMessage = 'オフライン（未同期）';
    } finally {
      _endSyncActivity();
      notifyListeners();
    }
  }

  void _beginSyncActivity() {
    _activeSyncJobs++;
    _isSyncing = true;
    notifyListeners();
  }

  void _endSyncActivity() {
    _activeSyncJobs = (_activeSyncJobs - 1).clamp(0, 1 << 30);
    _isSyncing = _activeSyncJobs > 0;
  }

  Future<void> _persistPendingFlag() async {
    await _preferences.setBool(_pendingPreferenceKey, _hasPendingLocalSync);
  }

  Future<void> _queueAssignmentCacheWrite(
    List<Assignment> items, {
    bool persistPending = false,
  }) {
    final write = _localWriteBarrier.then((_) async {
      await _writeCache(_cacheKey(null), items);
      if (persistPending) await _persistPendingFlag();
    });
    _localWriteBarrier = write.then<void>((_) {}, onError: (Object _) {});
    return write;
  }

  Future<void> _scheduleAll() async {
    if (!_notificationsEnabled) return;
    try {
      await _notifications.scheduleAll(_assignments);
    } catch (_) {
      // A notification scheduling problem must not affect local assignment
      // saves or the REST sync status.
    }
  }

  void _replace(Assignment updated) {
    _assignments = [
      for (final assignment in _assignments)
        if (assignment.id == updated.id) updated else assignment,
    ];
  }

  List<Assignment> _trimCompletedAssignments() {
    final limit = _completedRetentionLimit;
    final completed = completedAssignments;
    if (limit == keepAllCompleted || completed.length <= limit) return [];

    final now = DateTime.now();
    final removed = [
      for (final assignment in completed.skip(limit))
        assignment.copyWith(deleted: true, updatedAt: now),
    ];
    final byId = {for (final assignment in removed) assignment.id: assignment};
    _assignments = [
      for (final assignment in _assignments) byId[assignment.id] ?? assignment,
    ];
    return removed;
  }

  List<Assignment> _merge(List<Assignment> items) {
    final byId = <String, Assignment>{};
    for (final assignment in items) {
      final existing = byId[assignment.id];
      if (existing == null ||
          !assignment.updatedAt.isBefore(existing.updatedAt)) {
        byId[assignment.id] = assignment;
      }
    }
    return byId.values.toList();
  }

  String _cacheKey(String? userId) =>
      'noko.assignments.${userId ?? _guestUserKey}';

  String _retentionKey(String? userId) =>
      'pace.completed.retention.${userId ?? _guestUserKey}';

  Future<List<Assignment>> _loadAndMigrateLocalAssignments() async {
    final allKeys = await _preferences.getKeys();
    final cacheKeys = allKeys
        .where((key) => key.startsWith('noko.assignments.'))
        .toList();
    final cachedItems = <Assignment>[];
    for (final key in cacheKeys) {
      cachedItems.addAll(await _readCache(key));
    }
    final merged = _merge(cachedItems);
    if (cacheKeys.length > 1 ||
        (cacheKeys.isNotEmpty && !cacheKeys.contains(_cacheKey(null)))) {
      await _writeCache(_cacheKey(null), merged);
      for (final key in cacheKeys) {
        if (key != _cacheKey(null)) await _preferences.remove(key);
      }
    }

    // Move any account-specific retention preference to the local-only key.
    if (await _preferences.getInt(_retentionKey(null)) == null) {
      final legacyRetentionKey = allKeys
          .where(
            (key) =>
                key.startsWith('pace.completed.retention.') &&
                key != _retentionKey(null),
          )
          .firstOrNull;
      final legacyLimit = legacyRetentionKey == null
          ? null
          : await _preferences.getInt(legacyRetentionKey);
      if (legacyLimit != null &&
          completedRetentionOptions.contains(legacyLimit)) {
        await _preferences.setInt(_retentionKey(null), legacyLimit);
      }
    }
    _completedRetentionLimit =
        await _preferences.getInt(_retentionKey(null)) ?? keepAllCompleted;
    return merged;
  }

  Future<List<Assignment>> _readCache(String key) async {
    final saved = await _preferences.getString(key);
    if (saved == null || saved.isEmpty) return [];
    try {
      final rows = jsonDecode(saved) as List<dynamic>;
      return rows
          .map(
            (row) => Assignment.fromJson(Map<String, dynamic>.from(row as Map)),
          )
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> _writeCache(String key, List<Assignment> items) async {
    await _preferences.setString(
      key,
      jsonEncode(items.map((assignment) => assignment.toLocalJson()).toList()),
    );
  }
}
