import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'native_tracker_bridge.dart';

/// Native-only Supabase REST client. No privileged key is shipped in the app.
class CloudService extends ChangeNotifier {
  static final instance = CloudService();
  static const baseUrl = String.fromEnvironment('SUPABASE_URL',
      defaultValue: 'https://iaoqwxcyjkpvpqwoszih.supabase.co');
  // Publishable by design. RLS, not secrecy of this key, protects private data.
  static const publishableKey = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY',
      defaultValue: 'sb_publishable_sNduqq3F-AmpOI1olS2zkA_2zIouLeP');
  static const _vault = MethodChannel('com.terrastep.fyp/methods');
  Map<String, dynamic>? _session;
  Map<String, dynamic>? profile;
  List<String> achievements = [];
  final receipts = <String, Map<String, dynamic>>{};
  String? syncError;
  bool syncing = false;
  bool recoveryRequested = false;
  String? _lastAuthLink;
  Future<void>? _refreshing;
  Timer? _retry;
  String? get userId => (_session?['user'] as Map?)?['id'] as String?;
  String? get email => (_session?['user'] as Map?)?['email'] as String?;
  bool get signedIn => userId != null;
  bool get ranked => profile?['competition_opt_in'] == true;

  Future<void> initialize() async {
    try {
      final raw = await _vault.invokeMethod<String>('readAuthSession');
      if (raw != null) _session = Map<String, dynamic>.from(jsonDecode(raw) as Map);
    } on PlatformException { syncError = 'Secure account storage unavailable. Sign in again.'; }
    on MissingPluginException { /* Widget tests and unsupported platforms have no session. */ }
    _vault.setMethodCallHandler((call) async {
      if (call.method == 'authCallback' && call.arguments is String) await handleAuthLink(call.arguments as String);
    });
    await consumeAuthLink();
    _retry?.cancel();
    _retry = Timer.periodic(const Duration(minutes: 2), (_) { if (signedIn) sync(); });
    notifyListeners();
  }

  Future<void> consumeAuthLink() async {
    try {
      final link = await _vault.invokeMethod<String>('consumeAuthLink');
      if (link != null) await handleAuthLink(link);
    } on PlatformException { /* No link or platform unavailable. */ }
    on MissingPluginException { /* Not running on Android. */ }
  }
  Future<void> continueWithGoogle({bool link = false}) async {
    if (syncing) throw const CloudException('Wait for sync to finish before changing sign-in methods.');
    if (link && !signedIn) throw const CloudException('Sign in before linking Google.');
    final settings = await _http('GET', '/auth/v1/settings', authenticated: false);
    if (settings is! Map || (settings['external'] as Map?)?['google'] != true) {
      throw const CloudException('Google sign-in is not configured yet. Use email for now.');
    }
    final challenge = await _vault.invokeMethod<String>('prepareGoogleAuth', {'owner': link ? userId : null});
    if (challenge == null) throw const CloudException('Could not prepare secure Google sign-in.');
    final query = Uri(queryParameters: {
      'provider': 'google', 'redirect_to': 'io.terrastep.app://login-callback/',
      'code_challenge': challenge, 'code_challenge_method': 's256',
      'prompt': 'select_account',
    }).query;
    try {
      String url = '$baseUrl/auth/v1/authorize?$query';
      if (link) {
        final data = await _http('GET', '/auth/v1/user/identities/authorize?$query');
        url = (data as Map)['url'] as String;
      }
      await _vault.invokeMethod('openGoogleAuth', {'url': url});
    } catch (_) { await _vault.invokeMethod('clearGoogleAuth'); rethrow; }
  }

  Future<void> _exchangeGoogleCode(String code) async {
    final raw = await _vault.invokeMethod<String>('readGoogleAuth');
    if (raw == null) throw const CloudException('Google sign-in expired. Please start again.');
    final pending = jsonDecode(raw) as Map;
    if (DateTime.now().millisecondsSinceEpoch - (pending['created'] as num).toInt() > 600000 || pending['owner'] != null && pending['owner'] != userId) {
      await _vault.invokeMethod('clearGoogleAuth');
      throw const CloudException('Google sign-in expired or the account changed. Start again.');
    }
    final data = Map<String,dynamic>.from(await _http('POST', '/auth/v1/token?grant_type=pkce', authenticated: false,
      body: {'auth_code': code, 'code_verifier': pending['verifier']}) as Map);
    if (pending['owner'] != null && (data['user'] as Map?)?['id'] != pending['owner']) {
      throw const CloudException('Google linking returned a different account. Your account was not switched.');
    }
    await _saveSession(data);
    await _vault.invokeMethod('clearGoogleAuth');
    profile = null; receipts.clear(); achievements.clear();
    await loadProfile();
    unawaited(sync());
  }

  Future<void> handleAuthLink(String link) async {
    if (_lastAuthLink == link) return;
    final uri = Uri.tryParse(link);
    if (uri == null || uri.scheme != 'io.terrastep.app' || uri.host != 'login-callback') return;
    _lastAuthLink = link;
    try {
      final values = {...uri.queryParameters, ...Uri.splitQueryString(uri.fragment)};
      if (values['code'] != null) {
        if (syncing) throw const CloudException('Wait for sync, then retry Google sign-in.');
        await _exchangeGoogleCode(values['code']!);
        notifyListeners();
        return;
      }
      if (values['error_description'] != null) throw CloudException(values['error_description']!);
      if (values['access_token'] == null || values['refresh_token'] == null) return;
      if (syncing) throw const CloudException('Wait for the current sync, then reopen the email link.');
      final prior = _session;
      _session = {'access_token': values['access_token'], 'refresh_token': values['refresh_token'],
        'expires_at': DateTime.now().millisecondsSinceEpoch ~/ 1000 + (int.tryParse(values['expires_in'] ?? '') ?? 3600)};
      try {
        final user = await _http('GET', '/auth/v1/user');
        await _saveSession({..._session!, 'user': user});
      } catch (_) { _session = prior; rethrow; }
      profile = null; receipts.clear(); achievements.clear();
      recoveryRequested = values['type'] == 'recovery';
      await loadProfile();
      notifyListeners();
    } catch (e) { _lastAuthLink = null; syncError = 'Sign-in link could not be used: $e'; notifyListeners(); }
  }
  Future<void> updateRecoveredPassword(String password) async {
    await _http('PUT', '/auth/v1/user', body: {'password': password});
    recoveryRequested = false;
    notifyListeners();
  }

  Future<dynamic> _http(String method, String path, {Object? body,
      bool authenticated = true, Map<String, String>? headers}) async {
    if (authenticated) await _ensureFresh();
    final token = _session?['access_token'] as String?;
    if (authenticated && token == null) throw const CloudException('Sign in to continue.');
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
    try {
      final request = await client.openUrl(method, Uri.parse('$baseUrl$path')).timeout(const Duration(seconds: 20));
      request.headers.set('apikey', publishableKey);
      request.headers.contentType = ContentType.json;
      if (authenticated) request.headers.set('Authorization', 'Bearer $token');
      headers?.forEach(request.headers.set);
      if (body != null) request.write(jsonEncode(body));
      final response = await request.close().timeout(const Duration(seconds: 30));
      final raw = await utf8.decodeStream(response).timeout(const Duration(seconds: 30));
      dynamic value;
      try { value = raw.isEmpty ? null : jsonDecode(raw); } catch (_) { value = null; }
      if (response.statusCode >= 400) {
        final message = value is Map ? (value['msg'] ?? value['message'] ?? value['error_description']) : null;
        throw CloudException(message?.toString() ?? 'Service unavailable (${response.statusCode}). Retry later.');
      }
      return value;
    } on SocketException { throw const CloudException('Offline. Your walks remain saved on this phone.'); }
    on TimeoutException { throw const CloudException('Connection timed out. Your walks are safe; retry later.'); }
    finally { client.close(force: true); }
  }

  Future<void> _saveSession(Map<String, dynamic> session) async {
    session['expires_at'] ??= DateTime.now().millisecondsSinceEpoch ~/ 1000 + ((session['expires_in'] as num?)?.toInt() ?? 3600);
    await _vault.invokeMethod('writeAuthSession', {'value': jsonEncode(session)});
    _session = session;
    notifyListeners();
  }

  Future<void> _ensureFresh() async {
    if (_session == null) throw const CloudException('Sign in to continue.');
    final expiry = (_session!['expires_at'] as num?)?.toInt() ?? 0;
    if (expiry > DateTime.now().millisecondsSinceEpoch ~/ 1000 + 90) return;
    if (_refreshing != null) return _refreshing!;
    final completer = Completer<void>();
    _refreshing = completer.future;
    try {
      final data = await _http('POST', '/auth/v1/token?grant_type=refresh_token',
          authenticated: false, body: {'refresh_token': _session!['refresh_token']});
      await _saveSession(Map<String, dynamic>.from(data as Map));
      completer.complete();
    } catch (e, st) { completer.completeError(e, st); }
    finally { _refreshing = null; }
    return completer.future;
  }

  Future<String> authenticate(String email, String password, {bool create = false}) async {
    final data = await _http('POST', create ? '/auth/v1/signup?redirect_to=io.terrastep.app%3A%2F%2Flogin-callback%2F' : '/auth/v1/token?grant_type=password',
        authenticated: false, body: {'email': email.trim(), 'password': password});
    if (data is Map && data['access_token'] != null) {
      await _saveSession(Map<String, dynamic>.from(data));
      profile = null; receipts.clear(); achievements.clear();
      await loadProfile();
      unawaited(sync());
      return 'Signed in.';
    }
    return 'Check your email to confirm your account, then sign in.';
  }

  Future<void> requestRecovery(String email) async {
    await _http('POST', '/auth/v1/recover?redirect_to=io.terrastep.app%3A%2F%2Flogin-callback%2F', authenticated: false, body: {'email': email.trim()});
  }
  Future<void> confirmRecovery(String email, String code, String password) async {
    final data = await _http('POST', '/auth/v1/verify', authenticated: false,
        body: _recoveryBody(email, code));
    await _saveSession(Map<String, dynamic>.from(data as Map));
    await _http('PUT', '/auth/v1/user', body: {'password': password});
    await loadProfile();
  }
  static Map<String,dynamic> _recoveryBody(String email, String code) {
    final text = code.trim();
    final uri = Uri.tryParse(text);
    if (uri != null && uri.scheme == 'https' && uri.host == Uri.parse(baseUrl).host && uri.queryParameters['token'] != null) {
      return {'token_hash': uri.queryParameters['token'], 'type': 'recovery'};
    }
    return {'email': email.trim(), 'token': text, 'type': 'recovery'};
  }
  Future<void> signOut() async {
    if (syncing) throw const CloudException('Please wait for sync to finish.');
    try { await _http('POST', '/auth/v1/logout'); } catch (_) { /* Always allow local sign-out. */ }
    await _vault.invokeMethod('clearGoogleAuth');
    await _vault.invokeMethod('writeAuthSession', {'value': null});
    _session = null; profile = null; receipts.clear(); achievements.clear(); syncError = null; notifyListeners();
  }
  Future<void> loadProfile() async {
    final uid = userId;
    if (uid == null) return;
    final rows = await _http('GET', '/rest/v1/profiles?id=eq.$uid&select=*') as List;
    if (uid != userId) return;
    profile = rows.isEmpty ? null : Map<String, dynamic>.from(rows.first as Map);
    notifyListeners();
  }
  Future<void> updateProfile(Map<String, dynamic> patch) async {
    await _http('PATCH', '/rest/v1/profiles?id=eq.$userId', body: patch);
    await loadProfile();
  }
  Future<dynamic> rpc(String name, [Map<String, dynamic> body = const {}]) =>
      _http('POST', '/rest/v1/rpc/$name', body: body);

  /// Bind only walks explicitly started by this account. Never claim an old or
  /// another account's device history on sign-in. Room is the durable outbox.
  Future<void> bindWalk(String id) async {
    final uid = userId;
    if (uid == null) return;
    final prefs = await SharedPreferences.getInstance();
    final key = 'walk_owner_$id';
    final owner = prefs.getString(key);
    if (owner != null && owner != uid) throw const CloudException('This walk belongs to another account.');
    if (!await prefs.setString(key, uid)) throw const CloudException('Could not save sync ownership.');
    if (ranked) {
      try { await rpc('begin_ranked_walk', {'p_client_id': id}); }
      catch (_) { syncError = 'Started privately. No server ticket: this walk cannot earn ranked territory.'; notifyListeners(); }
    }
  }

  Future<void> sync() async {
    if (syncing || !signedIn) return;
    syncing = true; syncError = null; notifyListeners();
    final uid = userId!;
    try {
      final prefs = await SharedPreferences.getInstance();
      final sessions = await NativeTrackerBridge.getSavedSessions();
      for (final s in sessions) {
        if (uid != userId) break;
        final id = s['sessionId'] as String;
        if (s['status'] != 'COMPLETED' || (s['ownerId'] ?? prefs.getString('walk_owner_$id')) != uid) continue;
        if (prefs.getBool('synced_${uid}_$id') == true) continue;
        final summary = activityPayload(s, uid);
        receipts.putIfAbsent(id, () => {'status':'pending','reason':'Saved on this phone. Waiting for backup or a verification receipt; competitive results are unconfirmed here.'});
        notifyListeners();
        await _http('POST', '/rest/v1/activities?on_conflict=user_id,client_id', body: summary,
            headers: {'Prefer': 'resolution=ignore-duplicates'});
        receipts[id] = {'status':'pending','reason':'Private summary saved. Waiting for server verification; no territory is awarded while pending.'};
        notifyListeners();
        final detail = await NativeTrackerBridge.getSessionDetail(id);
        final receipt = await rpc('verify_walk', {'p_client_id': id, 'p_points': detail['points'] ?? []});
        receipts[id] = Map<String,dynamic>.from(receipt as Map);
        notifyListeners();
        await prefs.setBool('synced_${uid}_$id', true);
      }
      final rows = await _http('GET', '/rest/v1/verification_receipts?select=*&order=decided_at.desc&limit=500') as List;
      receipts.clear();
      for (final row in rows) { receipts[row['client_id'] as String] = Map<String, dynamic>.from(row as Map); }
      final badges = await _http('GET','/rest/v1/achievements?select=badge_id') as List;
      achievements = badges.map((dynamic row) => row['badge_id'] as String).toList();
      await loadProfile();
    } catch (e) { syncError = e.toString(); }
    finally { syncing = false; notifyListeners(); }
  }

  static Map<String, dynamic> activityPayload(Map<String, dynamic> s, String uid) => {
    'user_id': uid, 'client_id': s['sessionId'], 'title': s['title'],
    'started_at': DateTime.fromMillisecondsSinceEpoch((s['startTimeUtcMs'] as num).toInt(), isUtc: true).toIso8601String(),
    'ended_at': DateTime.fromMillisecondsSinceEpoch((s['endTimeUtcMs'] as num).toInt(), isUtc: true).toIso8601String(),
    'active_seconds': ((s['movingDurationMs'] as num).toInt() / 1000).floor(),
    'distance_m': s['totalDistanceMeters'], 'measured_steps': s['totalSteps'],
    'moving_seconds': ((s['observedMovingMs'] as num?)?.toInt() ?? 0) ~/ 1000,
    'estimated_active_kcal': s['estimatedActiveKcal'], 'calorie_model': s['calorieModel'], 'weight_kg_snapshot': s['weightKg'],
  };

  Future<List<Map<String,dynamic>>> getCloudActivities() async {
    final rows = await _http('GET', '/rest/v1/activities?select=*&order=started_at.desc&limit=1000') as List;
    return rows.map((dynamic row) => <String,dynamic>{
      'sessionId': row['client_id'], 'title': row['title'], 'totalSteps': row['measured_steps'],
      'totalDistanceMeters': row['distance_m'], 'status': 'COMPLETED',
      'observedMovingMs': (row['moving_seconds'] as num? ?? 0)*1000,
      'estimatedActiveKcal': row['estimated_active_kcal'], 'calorieModel': row['calorie_model'],
    }).toList();
  }

  Future<List<dynamic>> privacyZones() async => await _http('GET', '/rest/v1/privacy_zones?select=*') as List;
  Future<void> addZone(double lat, double lon, int radius) async {
    await _http('POST', '/rest/v1/privacy_zones', body: {'user_id': userId, 'latitude': lat, 'longitude': lon, 'radius_m': radius});
  }
  Future<void> deleteZone(String id) async => _http('DELETE', '/rest/v1/privacy_zones?id=eq.$id');
  Future<void> report(String? subject, String reason) async {
    await _http('POST', '/rest/v1/player_reports', body: {'reporter_id': userId, 'subject_id': subject, 'reason': reason});
  }
  Future<void> block(String subject) async {
    await _http('POST', '/rest/v1/player_blocks?on_conflict=user_id,blocked_id',
        headers: {'Prefer': 'resolution=ignore-duplicates'}, body: {'user_id': userId, 'blocked_id': subject});
  }
  Future<String> exportAccount() async {
    final data = <String, dynamic>{'exported_at': DateTime.now().toUtc().toIso8601String(), 'email': email};
    for (final table in ['profiles','activities','verification_receipts','privacy_zones','player_reports','player_blocks','achievements']) {
      final all = <dynamic>[];
      for (var offset = 0;; offset += 500) {
        final rows = await _http('GET', '/rest/v1/$table?select=*&limit=500&offset=$offset') as List;
        all.addAll(rows);
        if (rows.length < 500) break;
      }
      data[table] = all;
    }
    data['ranked_data'] = await rpc('export_my_ranked_data');
    return const JsonEncoder.withIndent('  ').convert(data);
  }
  Future<String> exportAccountFile() async {
    final text = await exportAccount();
    return (await _vault.invokeMethod<String>('writeAccountExport', {'json':text}))!;
  }
  Future<List<dynamic>> getBlockedPlayers() async => await _http('GET', '/rest/v1/player_blocks?select=blocked_id') as List;
  Future<void> unblock(String id) async { await _http('DELETE','/rest/v1/player_blocks?blocked_id=eq.$id'); }
  Future<void> clearLocalHistory() async {
    if (syncing) throw const CloudException('Wait for sync to finish first.');
    await _vault.invokeMethod('deleteLocalHistory');
    final prefs = await SharedPreferences.getInstance();
    for (final key in prefs.getKeys().where((k) => k.startsWith('walk_owner_') || k.startsWith('synced_')).toList()) {
      await prefs.remove(key);
    }
  }
  Future<void> deleteAccount() async {
    if (syncing) throw const CloudException('Wait for sync to finish before deleting.');
    await rpc('delete_my_account');
    await _vault.invokeMethod('deleteLocalHistory');
    final prefs = await SharedPreferences.getInstance();
    for (final key in prefs.getKeys().where((k) => k.startsWith('walk_owner_') || k.startsWith('synced_')).toList()) {
      await prefs.remove(key);
    }
    await signOut();
  }
}

class CloudException implements Exception {
  final String message;
  const CloudException(this.message);
  @override String toString() => message;
}
