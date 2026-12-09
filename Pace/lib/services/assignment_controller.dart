import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/assignment.dart';
import 'app_config.dart';
import 'notification_service.dart';

/// Holds the screen state and stores assignments on this device first.
///
/// When Supabase is configured and the student signs in, the same assignments
/// are merged with the cloud copy and kept in sync. Local data stays available
/// if the network is temporarily unavailable.
class AssignmentController extends ChangeNotifier {
  AssignmentController({
    required NotificationService notifications,
    required SupabaseClient? supabase,
  }) : this._(notifications, supabase);

  AssignmentController._(this._notifications, this._supabase);

  static const _guestUserKey = 'guest';
  static const _notificationPreferenceKey = 'noko.notifications.enabled';
  static const int keepAllCompleted = 0;
  static const List<int> completedRetentionOptions = [25, 50, 100, 300, 0];

  final NotificationService _notifications;
  final SupabaseClient? _supabase;
  final SharedPreferencesAsync _preferences = SharedPreferencesAsync();

  List<Assignment> _assignments = [];
  bool _notificationsEnabled = false;
  bool _waitingForNotificationSettings = false;
  int _completedRetentionLimit = keepAllCompleted;
  bool _isSyncing = false;
  String _syncMessage = 'この端末に保存';
  String? _userId;
  StreamSubscription<AuthState>? _authSubscription;
  StreamSubscription<List<Map<String, dynamic>>>? _cloudSubscription;

  List<Assignment> get assignments => List.unmodifiable(_assignments);
  bool get notificationsEnabled => _notificationsEnabled;
  int get completedRetentionLimit => _completedRetentionLimit;
  bool get isSyncing => _isSyncing;
  bool get hasCloudSetup => _supabase != null;
  bool get isSignedIn => _supabase?.auth.currentUser != null;
  String get syncMessage => _syncMessage;
  String? get accountEmail => _supabase?.auth.currentUser?.email;
  Set<String> get linkedProviders =>
      _supabase?.auth.currentUser?.identities
          ?.map((identity) => identity.provider)
          .toSet() ??
      const <String>{};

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
    _userId = _supabase?.auth.currentUser?.id;
    _completedRetentionLimit =
        await _preferences.getInt(_retentionKey(_userId)) ?? keepAllCompleted;
    _assignments = await _readCache(_cacheKey(_userId));

    _authSubscription = _supabase?.auth.onAuthStateChange.listen((state) {
      unawaited(_changeAccount(state.session?.user.id));
    });

    if (_userId != null) {
      unawaited(_loadRemoteRetentionLimit(_userId!));
      // Show the cached list immediately; network sync continues in the
      // background so an unavailable connection cannot delay the first screen.
      unawaited(syncNow());
    } else if (_supabase != null) {
      _syncMessage = 'ログインすると同期';
    }

    await refreshNotificationPermission();
    await _scheduleAll();
    notifyListeners();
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
    await _saveMutation(assignment);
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
    await _saveMutation(updated);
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
    // Keep a tombstone so a later sync does not bring a deleted item back.
    final updated = assignment.copyWith(
      deleted: true,
      updatedAt: DateTime.now(),
    );
    _replace(updated);
    await _saveMutation(updated);
  }

  Future<void> setCompletedRetentionLimit(int limit) async {
    if (!completedRetentionOptions.contains(limit)) return;
    _completedRetentionLimit = limit;
    if (limit == keepAllCompleted) {
      await _preferences.remove(_retentionKey(_userId));
    } else {
      await _preferences.setInt(_retentionKey(_userId), limit);
    }
    final userId = _userId;
    if (userId != null && _supabase != null) {
      unawaited(_saveRemoteRetentionLimit(userId, limit));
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

  Future<void> syncNow() async {
    final client = _supabase;
    final user = client?.auth.currentUser;
    if (client == null || user == null || user.id != _userId || _isSyncing) {
      return;
    }

    _isSyncing = true;
    _syncMessage = '同期中…';
    notifyListeners();
    try {
      final response = await client
          .from('assignments')
          .select()
          .eq('user_id', user.id);
      final cloudItems = (response as List)
          .map(
            (row) => Assignment.fromJson(Map<String, dynamic>.from(row as Map)),
          )
          .toList();
      final guestItems = await _readCache(_cacheKey(null));
      _assignments = _merge([..._assignments, ...guestItems, ...cloudItems]);

      if (_assignments.isNotEmpty) {
        await client
            .from('assignments')
            .upsert(
              _assignments
                  .map((assignment) => assignment.toDatabaseJson(user.id))
                  .toList(),
              onConflict: 'id',
            );
      }
      _userId = user.id;
      await _writeCache(_cacheKey(user.id), _assignments);
      if (guestItems.isNotEmpty) await _preferences.remove(_cacheKey(null));
      await _scheduleAll();
      _syncMessage = '同期済み';
      _watchCloudChanges(user.id);
    } catch (_) {
      // The local copy remains usable; tapping sync retries the cloud update.
      _syncMessage = '端末に保存・同期待ち';
    } finally {
      _isSyncing = false;
      notifyListeners();
    }
  }

  Future<void> signInWithGoogle() => _signIn(OAuthProvider.google);

  Future<void> signInWithApple() => _signIn(OAuthProvider.apple);

  Future<void> linkGoogleAccount() => _linkIdentity(OAuthProvider.google);

  Future<void> linkAppleAccount() => _linkIdentity(OAuthProvider.apple);

  Future<void> signOut() async {
    if (_supabase == null) return;
    await _supabase.auth.signOut();
  }

  Future<void> _signIn(OAuthProvider provider) async {
    final client = _supabase;
    if (client == null) throw StateError('Supabaseの設定がまだありません。');
    final opened = await client.auth.signInWithOAuth(
      provider,
      redirectTo: AppConfig.authCallbackUri,
    );
    if (!opened) throw StateError('ログイン画面を開けませんでした。');
  }

  Future<void> _linkIdentity(OAuthProvider provider) async {
    final client = _supabase;
    if (client == null || client.auth.currentUser == null) {
      throw StateError('先にログインしてください。');
    }
    final opened = await client.auth.linkIdentity(
      provider,
      redirectTo: AppConfig.authCallbackUri,
    );
    if (!opened) throw StateError('アカウント連携画面を開けませんでした。');
  }

  Future<void> _changeAccount(String? nextUserId) async {
    if (nextUserId == _userId) {
      // Identity linking can change provider details without changing the user ID.
      notifyListeners();
      return;
    }
    await _cloudSubscription?.cancel();
    await _writeCache(_cacheKey(_userId), _assignments);
    final previousUserId = _userId;
    _userId = nextUserId;
    final nextCache = await _readCache(_cacheKey(nextUserId));
    if (previousUserId == null && nextUserId != null) {
      // Keep any guest assignments visible until they have reached the cloud.
      _assignments = _merge([..._assignments, ...nextCache]);
    } else {
      _assignments = nextCache;
    }
    _syncMessage = nextUserId == null ? 'この端末に保存' : '同期中…';
    notifyListeners();

    if (nextUserId == null) {
      _completedRetentionLimit =
          await _preferences.getInt(_retentionKey(null)) ?? keepAllCompleted;
    } else {
      final accountLimit = await _preferences.getInt(_retentionKey(nextUserId));
      final guestLimit = previousUserId == null
          ? await _preferences.getInt(_retentionKey(null))
          : null;
      _completedRetentionLimit = accountLimit ?? guestLimit ?? keepAllCompleted;
      if (accountLimit == null && guestLimit != null) {
        if (guestLimit == keepAllCompleted) {
          await _preferences.remove(_retentionKey(nextUserId));
        } else {
          await _preferences.setInt(_retentionKey(nextUserId), guestLimit);
        }
      }
      await _loadRemoteRetentionLimit(nextUserId);
      await syncNow();
      _watchCloudChanges(nextUserId);
    }
  }

  void _watchCloudChanges(String userId) {
    final client = _supabase;
    if (client == null || _userId != userId) return;
    unawaited(_cloudSubscription?.cancel());
    _cloudSubscription = client
        .from('assignments')
        .stream(primaryKey: ['id'])
        .eq('user_id', userId)
        .listen(
          (rows) {
            unawaited(_applyCloudRows(userId, rows));
          },
          onError: (_) {
            _syncMessage = '端末に保存・同期待ち';
            notifyListeners();
          },
        );
  }

  Future<void> _applyCloudRows(
    String userId,
    List<Map<String, dynamic>> rows,
  ) async {
    if (_userId != userId) return;
    final cloudItems = rows.map(Assignment.fromJson).toList();
    _assignments = _merge([..._assignments, ...cloudItems]);
    await _writeCache(_cacheKey(userId), _assignments);
    await _scheduleAll();
    _syncMessage = '同期済み';
    notifyListeners();
  }

  Future<void> _saveMutation(Assignment assignment) async {
    await _saveMutations([assignment]);
  }

  Future<void> _saveMutations(List<Assignment> mutations) async {
    await _writeCache(_cacheKey(_userId), _assignments);
    notifyListeners();
    if (_notificationsEnabled) {
      try {
        await _scheduleAll();
      } catch (_) {
        _syncMessage = '課題は保存済み・通知を確認してください';
      }
    }
    final client = _supabase;
    final user = client?.auth.currentUser;
    if (client != null && user != null && user.id == _userId) {
      _syncMessage = '同期中…';
      unawaited(_syncMany(client, user.id, mutations));
    }
    notifyListeners();
  }

  Future<void> _syncMany(
    SupabaseClient client,
    String userId,
    List<Assignment> assignments,
  ) async {
    try {
      await client
          .from('assignments')
          .upsert(
            assignments
                .map((assignment) => assignment.toDatabaseJson(userId))
                .toList(),
            onConflict: 'id',
          );
      if (_userId == userId) _syncMessage = '同期済み';
    } catch (_) {
      if (_userId == userId) _syncMessage = '端末に保存・同期待ち';
    }
    notifyListeners();
  }

  Future<void> _scheduleAll() async {
    if (!_notificationsEnabled) return;
    try {
      await _notifications.scheduleAll(_assignments);
    } catch (_) {
      _syncMessage = '課題は保存済み・通知を確認してください';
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

  Future<void> _loadRemoteRetentionLimit(String userId) async {
    final client = _supabase;
    if (client == null) return;
    try {
      final settings = await client
          .from('user_settings')
          .select('completed_retention_limit')
          .eq('user_id', userId)
          .maybeSingle();
      if (_userId != userId) return;

      if (settings == null) {
        await _saveRemoteRetentionLimit(userId, _completedRetentionLimit);
        return;
      }
      final limit = settings['completed_retention_limit'] as int?;
      if (limit == null || !completedRetentionOptions.contains(limit)) return;
      _completedRetentionLimit = limit;
      if (limit == keepAllCompleted) {
        await _preferences.remove(_retentionKey(userId));
      } else {
        await _preferences.setInt(_retentionKey(userId), limit);
      }
      final removed = _trimCompletedAssignments();
      if (removed.isEmpty) {
        notifyListeners();
      } else {
        await _saveMutations(removed);
      }
    } catch (_) {
      // Keep the cached setting when the settings table is not yet available.
    }
  }

  Future<void> _saveRemoteRetentionLimit(String userId, int limit) async {
    final client = _supabase;
    if (client == null) return;
    try {
      await client.from('user_settings').upsert({
        'user_id': userId,
        'completed_retention_limit': limit,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      }, onConflict: 'user_id');
    } catch (_) {
      if (_userId == userId) {
        _syncMessage = '端末に保存・設定の同期待ち';
        notifyListeners();
      }
    }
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

  @override
  void dispose() {
    unawaited(_authSubscription?.cancel());
    unawaited(_cloudSubscription?.cancel());
    super.dispose();
  }
}
