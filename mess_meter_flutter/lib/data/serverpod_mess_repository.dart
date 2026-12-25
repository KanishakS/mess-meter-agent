import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../domain/meal_state.dart';
import 'local_mess_repository.dart';
import 'mess_repository.dart';

/// Serverpod / Backend repository adapter.
///
/// Uses the server URL injected at build time via:
///   `--dart-define=SERVERPOD_URL=https://api.<your-project>.serverpod.space/`
///
/// Calls the live server voice endpoint (`POST /api/v1/voice/speak`) when
/// configured and falls back cleanly to [LocalMessRepository] Hindi text when
/// the server or audio is unavailable.
class ServerpodMessRepository implements MessRepository {
  ServerpodMessRepository({
    required this.serverUrl,
    LocalMessRepository? fallback,
    http.Client? httpClient,
  })  : _fallback = fallback ?? LocalMessRepository(),
        _httpClient = httpClient ?? http.Client();

  final String serverUrl;
  final LocalMessRepository _fallback;
  final http.Client _httpClient;
  String? _token;

  bool get isConfigured => serverUrl.trim().isNotEmpty;

  String get _normalizedBaseUrl {
    final trimmed = serverUrl.trim();
    return trimmed.endsWith('/')
        ? trimmed.substring(0, trimmed.length - 1)
        : trimmed;
  }

  @override
  Future<SessionUser> seededLogin({required UserRole role, required String pin}) =>
      _fallback.seededLogin(role: role, pin: pin);

  @override
  Future<MealSnapshot> getTodayMeal({required int mealId, required int studentId}) =>
      _fallback.getTodayMeal(mealId: mealId, studentId: studentId);

  @override
  Stream<MealSnapshot> watchTodayMeal({required int mealId, required int studentId}) =>
      _fallback.watchTodayMeal(mealId: mealId, studentId: studentId);

  @override
  Future<MealSnapshot> toggleOptOut({
    required int studentId,
    required int mealId,
    required String action,
    String? idempotencyKey,
  }) =>
      _fallback.toggleOptOut(
        studentId: studentId,
        mealId: mealId,
        action: action,
        idempotencyKey: idempotencyKey,
      );

  @override
  Future<PrepSheet> getPrepSheet({required int mealId}) =>
      _fallback.getPrepSheet(mealId: mealId);

  @override
  Future<LearningRecommendation> recordLeftover({
    required int mealId,
    required String dish,
    required int leftoverGrams,
  }) =>
      _fallback.recordLeftover(
        mealId: mealId,
        dish: dish,
        leftoverGrams: leftoverGrams,
      );

  @override
  Future<WardenSummary> getWardenSummary({String range = '7d'}) =>
      _fallback.getWardenSummary(range: range);

  @override
  Future<PrepSheet> getWhatIf({required int mealId, required int students}) =>
      _fallback.getWhatIf(mealId: mealId, students: students);

  @override
  Future<MealSnapshot> triggerAnomalyScenario({required int mealId}) =>
      _fallback.triggerAnomalyScenario(mealId: mealId);

  @override
  Future<VoiceSpeakResponse> speakPrepSheet({
    required int mealId,
    bool simulateFailure = false,
  }) async {
    debugPrint(
      '[Sunao][Serverpod] speakPrepSheet mealId=$mealId '
      'simulateFailure=$simulateFailure isConfigured=$isConfigured',
    );
    if (simulateFailure || !isConfigured) {
      return _fallback.speakPrepSheet(
        mealId: mealId,
        simulateFailure: simulateFailure,
      );
    }

    try {
      await _ensureAuthToken();
      var response = await _postSpeak(mealId);
      debugPrint(
        '[Sunao][Serverpod] POST /api/v1/voice/speak '
        'status=${response.statusCode} bodyLen=${response.body.length}',
      );
      if (response.statusCode == 401) {
        _token = null;
        await _ensureAuthToken(forceRefresh: true);
        response = await _postSpeak(mealId);
        debugPrint(
          '[Sunao][Serverpod] retry POST /api/v1/voice/speak '
          'status=${response.statusCode} bodyLen=${response.body.length}',
        );
      }

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          final serverText = (decoded['text'] ?? '').toString().trim();
          final audioBase64 = decoded['audioBase64']?.toString();
          final hasAudio = audioBase64 != null && audioBase64.trim().isNotEmpty;
          final isFallback = decoded['isFallback'] == true || !hasAudio;
          debugPrint(
            '[Sunao][Serverpod] parsed source=${decoded['source']} '
            'isFallback=$isFallback textLen=${serverText.length} '
            'audioBase64Len=${audioBase64?.length ?? 0} notice=${decoded['notice']}',
          );
          final localFallback = serverText.isEmpty
              ? await _fallback.speakPrepSheet(
                  mealId: mealId,
                  simulateFailure: true,
                )
              : null;

          return VoiceSpeakResponse(
            text: serverText.isNotEmpty ? serverText : localFallback!.text,
            source: isFallback
                ? 'text_fallback'
                : (decoded['source'] ?? 'gnani_tts').toString(),
            isFallback: isFallback,
            audioBase64: isFallback ? null : audioBase64,
            notice: decoded['notice']?.toString() ??
                (isFallback
                    ? 'Voice audio unavailable. Showing deterministic Hindi script.'
                    : null),
          );
        }
      }
    } catch (e) {
      debugPrint('[Sunao][Serverpod] error=$e — falling back to local Hindi text');
      // Fall back to deterministic local Hindi text below.
    }

    final local = await _fallback.speakPrepSheet(
      mealId: mealId,
      simulateFailure: true,
    );
    return VoiceSpeakResponse(
      text: local.text,
      source: 'text_fallback',
      isFallback: true,
      notice: 'Voice server unavailable. Showing deterministic Hindi script.',
    );
  }

  Future<void> _ensureAuthToken({bool forceRefresh = false}) async {
    if (!forceRefresh && _token != null && _token!.isNotEmpty) return;
    final uri = Uri.parse('$_normalizedBaseUrl/api/v1/auth/login');
    final res = await _httpClient
        .post(
          uri,
          headers: const <String, String>{'Content-Type': 'application/json'},
          body: jsonEncode(const <String, Object?>{
            'role': 'kitchen',
            'pin': '',
          }),
        )
        .timeout(const Duration(seconds: 4));
    if (res.statusCode >= 200 && res.statusCode < 300) {
      final decoded = jsonDecode(res.body);
      if (decoded is Map<String, dynamic>) {
        final token = decoded['token']?.toString();
        if (token != null && token.isNotEmpty) {
          _token = token;
        }
      }
    }
  }

  Future<http.Response> _postSpeak(int mealId) {
    final uri = Uri.parse('$_normalizedBaseUrl/api/v1/voice/speak');
    return _httpClient
        .post(
          uri,
          headers: <String, String>{
            'Content-Type': 'application/json',
            if (_token != null && _token!.isNotEmpty)
              'Authorization': 'Bearer $_token',
          },
          body: jsonEncode(<String, Object?>{'mealId': mealId}),
        )
        .timeout(const Duration(seconds: 6));
  }

  @override
  Future<VoiceProposal> transcribeCorrection({
    required int mealId,
    required String transcriptInput,
  }) =>
      _fallback.transcribeCorrection(
        mealId: mealId,
        transcriptInput: transcriptInput,
      );

  @override
  Future<MealSnapshot> confirmCorrection({required String proposalId}) =>
      _fallback.confirmCorrection(proposalId: proposalId);

  @override
  Future<MealSnapshot> resetDemo() => _fallback.resetDemo();
}
