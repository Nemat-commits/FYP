import 'package:flutter/services.dart';
import 'dart:convert';

class NativeTrackerBridge {
  static const MethodChannel _methods = MethodChannel('com.terrastep.fyp/methods');
  static const EventChannel _telemetry = EventChannel('com.terrastep.fyp/telemetry');

  static Stream<Map<String, dynamic>> get telemetryStream =>
      _telemetry.receiveBroadcastStream().map((event) => Map<String, dynamic>.from(event as Map));

  static Future<Map<String,dynamic>> currentHex(double lat, double lon) async {
    final raw = await _methods.invokeMethod<String>('getCurrentHex', {'latitude':lat,'longitude':lon});
    if (raw == null) throw StateError('Current hex unavailable');
    return Map<String,dynamic>.from(jsonDecode(raw) as Map);
  }

  static Future<void> startLocationPreview() async {
    await _methods.invokeMethod('startLocationPreview');
  }

  static Future<void> stopLocationPreview() async {
    await _methods.invokeMethod('stopLocationPreview');
  }

  static Future<Map<String, dynamic>> getDiagnostics() async {
    final res = await _methods.invokeMethod('getDiagnostics');
    return Map<String, dynamic>.from(res as Map);
  }

  static Future<Map<String, dynamic>> startWalk({String? ownerId, double? weightKg}) async {
    final res = await _methods.invokeMethod('startWalk', {'ownerId': ownerId, 'weightKg': weightKg});
    return Map<String, dynamic>.from(res as Map);
  }

  static Future<Map<String, dynamic>> pauseWalk() async {
    final res = await _methods.invokeMethod('pauseWalk');
    return Map<String, dynamic>.from(res as Map);
  }

  static Future<Map<String, dynamic>> resumeWalk() async {
    final res = await _methods.invokeMethod('resumeWalk');
    return Map<String, dynamic>.from(res as Map);
  }

  static Future<Map<String, dynamic>> finishWalk() async {
    final res = await _methods.invokeMethod('finishWalk');
    return Map<String, dynamic>.from(res as Map);
  }

  static Future<List<Map<String, dynamic>>> getSavedSessions() async {
    final res = await _methods.invokeMethod('getSavedSessions') as List;
    return res.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  static Future<Map<String, dynamic>> getSessionDetail(String sessionId) async {
    final res = await _methods.invokeMethod('getSessionDetail', {'sessionId': sessionId});
    return Map<String, dynamic>.from(res as Map);
  }

  static Future<String> prepareShareGpx(String sessionId, {bool trimmed = true, List<dynamic> zones = const []}) async =>
    (await _methods.invokeMethod<String>('prepareShareGpx', {'sessionId': sessionId, 'trimmed': trimmed, 'zones': zones}))!;

  static Future<String> exportToDownloads(String sessionId) async {
    final res = await _methods.invokeMethod('exportToDownloads', {'sessionId': sessionId});
    return res as String;
  }

}
