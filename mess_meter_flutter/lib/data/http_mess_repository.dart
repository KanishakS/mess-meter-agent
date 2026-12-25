import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../domain/meal_state.dart';
import 'local_mess_repository.dart';
import 'mess_repository.dart';

/// Live HTTP repository talking directly to the Mess-Meter Dart backend
/// (`mess_meter_server/bin/server.dart`). Supports newly registered users
/// created from the Admin Dashboard (`/admin`).
class HttpMessRepository implements MessRepository {
  HttpMessRepository({
    required String baseUrl,
    http.Client? client,
    LocalMessRepository? fallback,
  })  : _baseUrl = baseUrl.endsWith('/')
            ? baseUrl.substring(0, baseUrl.length - 1)
            : baseUrl,
        _client = client ?? http.Client(),
        _fallback = fallback ?? LocalMessRepository();

  final String _baseUrl;
  final http.Client _client;
  final LocalMessRepository _fallback;
  String? _token;
  int _lastUserId = 1;

  final StreamController<MealSnapshot> _stream =
      StreamController<MealSnapshot>.broadcast();

  String get baseUrl => _baseUrl;

  Map<String, String> _headers() => <String, String>{
        'Content-Type': 'application/json',
        if (_token != null && _token!.isNotEmpty) 'Authorization': 'Bearer $_token',
      };

  Future<Map<String, dynamic>> _req(
    String method,
    String path, {
    Map<String, Object?>? body,
  }) async {
    final uri = Uri.parse('$_baseUrl$path');
    final http.Response res;
    if (method == 'GET') {
      res = await _client.get(uri, headers: _headers()).timeout(const Duration(seconds: 6));
    } else if (method == 'POST') {
      res = await _client
          .post(uri, headers: _headers(), body: jsonEncode(body ?? const <String, Object?>{}))
          .timeout(const Duration(seconds: 6));
    } else {
      throw UnsupportedError('Unsupported method: $method');
    }

    if (path.contains('/voice/')) {
      debugPrint('[Sunao][Http] $method $path status=${res.statusCode} bodyLen=${res.body.length}');
    }

    final decoded = jsonDecode(res.body);
    if (res.statusCode >= 200 && res.statusCode < 300) {
      return decoded is Map<String, dynamic>
          ? decoded
          : <String, dynamic>{'data': decoded};
    }
    final err = decoded is Map<String, dynamic>
        ? (decoded['error']?.toString() ?? 'HTTP ${res.statusCode}')
        : 'HTTP ${res.statusCode}';
    throw StateError(err);
  }

  /// Login using an admin-registered Roll No / Staff ID + PIN.
  Future<SessionUser> loginWithCredentials({
    required String rollNo,
    required String pin,
  }) async {
    final res = await _req(
      'POST',
      '/api/v1/auth/login',
      body: <String, Object?>{'rollNo': rollNo, 'pin': pin},
    );
    _token = res['token']?.toString();
    final u = _parseUser(res['user'] as Map<String, dynamic>);
    _lastUserId = u.id;
    return u;
  }

  @override
  Future<SessionUser> seededLogin({
    required UserRole role,
    required String pin,
  }) async {
    final res = await _req(
      'POST',
      '/api/v1/auth/login',
      body: <String, Object?>{
        'role': role.name,
        'pin': pin,
      },
    );
    _token = res['token']?.toString();
    final u = _parseUser(res['user'] as Map<String, dynamic>);
    _lastUserId = u.id;
    return u;
  }

  @override
  Future<MealSnapshot> getTodayMeal({required int mealId, required int studentId}) async {
    final res = await _req('GET', '/api/v1/meals/today?mealId=$mealId&studentId=$studentId');
    return _parseSnapshot(res);
  }

  @override
  Stream<MealSnapshot> watchTodayMeal({required int mealId, required int studentId}) async* {
    yield await getTodayMeal(mealId: mealId, studentId: studentId);
    yield* _stream.stream.where((s) => s.mealId == mealId);
  }

  @override
  Future<MealSnapshot> toggleOptOut({
    required int studentId,
    required int mealId,
    required String action,
    String? idempotencyKey,
  }) async {
    final res = await _req(
      'POST',
      '/api/v1/opt-outs/toggle',
      body: <String, Object?>{
        'studentId': studentId,
        'mealId': mealId,
        'action': action,
        if (idempotencyKey != null) 'idempotencyKey': idempotencyKey,
      },
    );
    final snap = _parseSnapshot(res);
    _stream.add(snap);
    return snap;
  }

  @override
  Future<PrepSheet> getPrepSheet({required int mealId}) async {
    final res = await _req('GET', '/api/v1/kitchen/prep?mealId=$mealId');
    return _parsePrepSheet(res);
  }

  @override
  Future<LearningRecommendation> recordLeftover({
    required int mealId,
    required String dish,
    required int leftoverGrams,
  }) async {
    final res = await _req(
      'POST',
      '/api/v1/kitchen/leftovers',
      body: <String, Object?>{
        'mealId': mealId,
        'dish': dish,
        'leftoverGrams': leftoverGrams,
      },
    );
    return _parseRec(res);
  }

  @override
  Future<WardenSummary> getWardenSummary({String range = '7d'}) async {
    final res = await _req('GET', '/api/v1/warden/summary?range=$range');
    final rawTrend = (res['trendPoints'] as List<dynamic>? ?? const <dynamic>[]);
    const weekdays = <String>['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final points = rawTrend.map((e) {
      final m = e as Map<String, dynamic>;
      final dk = (m['dateKey'] ?? '').toString();
      final dt = DateTime.tryParse(dk) ?? DateTime.now();
      final isToday = m['isToday'] == true;
      return DailyTrendPoint(
        label: isToday ? 'Today' : weekdays[dt.weekday - 1],
        dateKey: dk,
        isToday: isToday,
        preparedGrams: (m['preparedGrams'] as num).round(),
        consumedGrams: (m['consumedGrams'] as num).round(),
        leftoverGrams: (m['leftoverGrams'] as num).round(),
        wastedGrams: (m['wastedGrams'] as num).round(),
        savedGrams: (m['savedGrams'] as num).round(),
        accuracyPercent: (m['accuracyPercent'] as num).round(),
      );
    }).toList(growable: false);

    final recs = (res['recommendations'] as List<dynamic>? ?? const <dynamic>[])
        .map((e) => _parseRec(e as Map<String, dynamic>))
        .toList(growable: false);
    final alerts = (res['alerts'] as List<dynamic>? ?? const <dynamic>[])
        .map((e) => _parseAlert(e as Map<String, dynamic>))
        .toList(growable: false);

    return WardenSummary(
      range: (res['range'] ?? range).toString(),
      totalStudentsFourMeals: (res['totalStudentsFourMeals'] as num).round(),
      foodSavedGrams: (res['foodSavedGrams'] as num).round(),
      foodWastedGrams: (res['foodWastedGrams'] as num).round(),
      foodLeftoverGrams: (res['foodLeftoverGrams'] as num).round(),
      foodPreparedGrams: (res['foodPreparedGrams'] as num).round(),
      foodConsumedGrams: (res['foodConsumedGrams'] as num).round(),
      predictionAccuracyPercent: (res['predictionAccuracyPercent'] as num).round(),
      predictedStudents: (res['predictedStudents'] as num).round(),
      actualStudentsDemo: (res['actualStudentsDemo'] as num).round(),
      trendPoints: points,
      recommendations: recs,
      alerts: alerts,
    );
  }

  @override
  Future<PrepSheet> getWhatIf({required int mealId, required int students}) async {
    final res = await _req('GET', '/api/v1/warden/what-if?mealId=$mealId&students=$students');
    return _parsePrepSheet(res);
  }

  @override
  Future<MealSnapshot> triggerAnomalyScenario({required int mealId}) async {
    final res = await _req(
      'POST',
      '/api/v1/warden/anomaly-demo',
      body: <String, Object?>{'mealId': mealId},
    );
    final snap = _parseSnapshot(res);
    _stream.add(snap);
    return snap;
  }

  @override
  Future<VoiceSpeakResponse> speakPrepSheet({
    required int mealId,
    bool simulateFailure = false,
  }) async {
    debugPrint(
      '[Sunao][Http] speakPrepSheet mealId=$mealId simulateFailure=$simulateFailure '
      'baseUrl=$_baseUrl hasToken=${_token != null && _token!.isNotEmpty}',
    );
    if (simulateFailure) {
      return _localSpeakFallback(
        mealId: mealId,
        notice: 'Voice timeout simulated (2.5s limit). Showing deterministic Hindi script.',
      );
    }

    try {
      final res = await _req(
        'POST',
        '/api/v1/voice/speak',
        body: <String, Object?>{'mealId': mealId},
      );
      final text = (res['text'] ?? '').toString();
      final audioBase64 = res['audioBase64']?.toString();
      final hasAudio = audioBase64 != null && audioBase64.trim().isNotEmpty;
      final isFallback = res['isFallback'] == true || !hasAudio;
      debugPrint(
        '[Sunao][Http] parsed source=${res['source']} isFallback=$isFallback '
        'textLen=${text.length} audioBase64Len=${audioBase64?.length ?? 0} '
        'notice=${res['notice']}',
      );
      final fallback = text.trim().isEmpty
          ? await _localSpeakFallback(mealId: mealId)
          : null;
      return VoiceSpeakResponse(
        text: text.trim().isNotEmpty ? text : fallback!.text,
        source: isFallback
            ? 'text_fallback'
            : (res['source'] ?? 'gnani_tts').toString(),
        isFallback: isFallback,
        audioBase64: isFallback ? null : audioBase64,
        notice: res['notice']?.toString(),
      );
    } catch (e) {
      debugPrint('[Sunao][Http] error=$e — falling back to local Hindi text');
      return _localSpeakFallback(
        mealId: mealId,
        notice: 'Voice server unavailable. Showing deterministic Hindi script.',
      );
    }
  }

  Future<VoiceSpeakResponse> _localSpeakFallback({
    required int mealId,
    String? notice,
  }) async {
    try {
      final prep = await getPrepSheet(mealId: mealId);
      return VoiceSpeakResponse(
        text: prep.spokenHindiLine,
        source: 'text_fallback',
        isFallback: true,
        notice: notice ?? 'Showing deterministic Hindi script.',
      );
    } catch (_) {
      final local = await _fallback.speakPrepSheet(
        mealId: mealId,
        simulateFailure: true,
      );
      return VoiceSpeakResponse(
        text: local.text,
        source: 'text_fallback',
        isFallback: true,
        notice: notice ?? local.notice,
      );
    }
  }

  @override
  Future<VoiceProposal> transcribeCorrection({
    required int mealId,
    required String transcriptInput,
  }) async {
    final res = await _req(
      'POST',
      '/api/v1/voice/proposal',
      body: <String, Object?>{'mealId': mealId, 'transcript': transcriptInput},
    );
    return VoiceProposal(
      proposalId: (res['proposalId'] ?? '').toString(),
      mealId: (res['mealId'] as num).round(),
      transcript: (res['transcript'] ?? '').toString(),
      parsedIntent: (res['parsedIntent'] ?? 'unsupported').toString(),
      targetDish: res['targetDish']?.toString(),
      proposedValue: (res['proposedValue'] as num?)?.round() ?? 0,
      displaySummary: (res['displaySummary'] ?? '').toString(),
      isSupported: res['isSupported'] == true,
      errorMessage: res['errorMessage']?.toString(),
    );
  }

  @override
  Future<MealSnapshot> confirmCorrection({required String proposalId}) async {
    final res = await _req(
      'POST',
      '/api/v1/voice/confirm',
      body: <String, Object?>{'proposalId': proposalId},
    );
    final snap = _parseSnapshot(res);
    _stream.add(snap);
    return snap;
  }

  @override
  Future<MealSnapshot> resetDemo() async {
    return getTodayMeal(mealId: 104, studentId: _lastUserId);
  }

  SessionUser _parseUser(Map<String, dynamic> m) {
    final roleStr = (m['role'] ?? 'student').toString();
    final role = switch (roleStr) {
      'kitchen' => UserRole.kitchen,
      'warden' => UserRole.warden,
      _ => UserRole.student,
    };
    return SessionUser(
      id: (m['id'] as num).round(),
      name: (m['name'] ?? '').toString(),
      rollNo: (m['rollNo'] ?? '').toString(),
      hostelBlock: (m['hostelBlock'] ?? '').toString(),
      role: role,
      mealCredits: (m['mealCredits'] as num?)?.round() ?? 0,
      course: (m['course'] ?? '').toString(),
      batch: (m['batch'] ?? '').toString(),
      semester: (m['semester'] ?? '').toString(),
      isDemo: m['isDemo'] == true,
    );
  }

  PrepSheet _parsePrepSheet(Map<String, dynamic> m) {
    return PrepSheet(
      mealId: (m['mealId'] as num).round(),
      mealType: (m['mealType'] ?? 'dinner').toString(),
      menuName: (m['menuName'] ?? '').toString(),
      planVersion: (m['planVersion'] as num).round(),
      effectiveExpected: (m['effectiveExpected'] as num).round(),
      activeOptOuts: (m['activeOptOuts'] as num).round(),
      riceGrams: (m['riceGrams'] as num).round(),
      dalGrams: (m['dalGrams'] as num).round(),
      vegGrams: (m['vegGrams'] as num).round(),
      chaiMl: (m['chaiMl'] as num).round(),
      pakodeGrams: (m['pakodeGrams'] as num).round(),
      ricePerStudentGrams: (m['ricePerStudentGrams'] as num).round(),
      dalPerStudentGrams: (m['dalPerStudentGrams'] as num).round(),
      vegPerStudentGrams: (m['vegPerStudentGrams'] as num).round(),
      pakkaBatchStudents: (m['pakkaBatchStudents'] as num).round(),
      topUpBoundStudents: (m['topUpBoundStudents'] as num).round(),
      guardStatus: (m['guardStatus'] ?? 'normal').toString(),
      guardMessage: m['guardMessage']?.toString(),
      spokenHindiLine: (m['spokenHindiLine'] ?? '').toString(),
      isSnacks: m['isSnacks'] == true,
    );
  }

  MealSnapshot _parseSnapshot(Map<String, dynamic> m) {
    final slots = (m['slots'] as List<dynamic>? ?? const <dynamic>[]).map((s) {
      final sm = s as Map<String, dynamic>;
      final items = (sm['items'] as List<dynamic>? ?? const <dynamic>[]).map((it) {
        final im = it as Map<String, dynamic>;
        return MenuItemRow(
          name: (im['name'] ?? '').toString(),
          category: (im['category'] ?? '').toString(),
        );
      }).toList(growable: false);
      return MealSlotInfo(
        mealId: (sm['mealId'] as num).round(),
        type: (sm['type'] ?? 'dinner').toString(),
        label: (sm['label'] ?? '').toString(),
        cutoffLabel: (sm['cutoffLabel'] ?? '').toString(),
        cutoffAt: DateTime.tryParse((sm['cutoffAt'] ?? '').toString()) ?? DateTime.now(),
        menuName: (sm['menuName'] ?? '').toString(),
        items: items,
        isOpen: sm['isOpen'] == true,
        hoursRemainingLabel: (sm['hoursRemainingLabel'] ?? '').toString(),
      );
    }).toList(growable: false);

    final alerts = (m['alerts'] as List<dynamic>? ?? const <dynamic>[])
        .map((a) => _parseAlert(a as Map<String, dynamic>))
        .toList(growable: false);

    final feed = (m['activityFeed'] as List<dynamic>? ?? const <dynamic>[]).map((f) {
      final fm = f as Map<String, dynamic>;
      return ActivityItem(
        eventType: (fm['eventType'] ?? '').toString(),
        actorRole: (fm['actorRole'] ?? '').toString(),
        message: (fm['message'] ?? '').toString(),
        deltaCount: (fm['deltaCount'] as num?)?.round() ?? 0,
        createdAt: DateTime.tryParse((fm['createdAt'] ?? '').toString()) ?? DateTime.now(),
      );
    }).toList(growable: false);

    return MealSnapshot(
      dateKey: (m['dateKey'] ?? '').toString(),
      mealId: (m['mealId'] as num).round(),
      mealType: (m['mealType'] ?? 'dinner').toString(),
      menuName: (m['menuName'] ?? '').toString(),
      cutoffAt: DateTime.tryParse((m['cutoffAt'] ?? '').toString()) ?? DateTime.now(),
      studentOptedOut: m['studentOptedOut'] == true,
      slots: slots,
      prepSheet: _parsePrepSheet(m['prepSheet'] as Map<String, dynamic>),
      predictedExpectedDemoLogic: (m['predictedExpectedDemoLogic'] as num?)?.round() ?? 0,
      silentNonResponderEstimate: (m['silentNonResponderEstimate'] as num?)?.round() ?? 0,
      alerts: alerts,
      activityFeed: feed,
      isDemo: m['isDemo'] == true,
      syncedAt: DateTime.tryParse((m['syncedAt'] ?? '').toString()) ?? DateTime.now(),
    );
  }

  AgentAlertItem _parseAlert(Map<String, dynamic> m) => AgentAlertItem(
        id: (m['id'] ?? '').toString(),
        type: (m['type'] ?? '').toString(),
        message: (m['message'] ?? '').toString(),
        status: (m['status'] ?? '').toString(),
        baselineOptOuts: (m['baselineOptOuts'] as num?)?.round() ?? 0,
        observedOptOuts: (m['observedOptOuts'] as num?)?.round() ?? 0,
        spikePercent: (m['spikePercent'] as num?)?.round() ?? 0,
        createdAt: DateTime.tryParse((m['createdAt'] ?? '').toString()) ?? DateTime.now(),
      );

  LearningRecommendation _parseRec(Map<String, dynamic> m) => LearningRecommendation(
        dish: (m['dish'] ?? '').toString(),
        displayDish: (m['displayDish'] ?? '').toString(),
        leftoverGrams: (m['leftoverGrams'] as num?)?.round() ?? 0,
        previousPortionGrams: (m['previousPortionGrams'] as num?)?.round() ?? 0,
        suggestedPortionGrams: (m['suggestedPortionGrams'] as num?)?.round() ?? 0,
        changed: m['changed'] == true,
        reason: (m['reason'] ?? '').toString(),
      );
}
