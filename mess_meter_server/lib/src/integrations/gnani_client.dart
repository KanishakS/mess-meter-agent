import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:http/http.dart' as http;

/// Server-only Gnani Voice REST proxy client.
///
/// SECURITY RULE: The Gnani API key comes EXCLUSIVELY from
/// `mess_meter_server/config/passwords.yaml` or Serverpod Cloud secrets.
/// NEVER pass or expose this key to the Flutter client, and NEVER log it.
class GnaniClient {
  GnaniClient({
    required String apiKey,
    http.Client? httpClient,
    this.timeout = const Duration(milliseconds: 2500),
  })  : _apiKey = apiKey,
        _httpClient = httpClient ?? http.Client();

  static final Uri ttsEndpoint = Uri.parse('https://api.vachana.ai/api/v1/tts/inference');
  static final Uri sttEndpoint = Uri.parse('https://api.vachana.ai/stt/v3');

  final String _apiKey;
  final http.Client _httpClient;
  final Duration timeout;

  bool get isConfigured => _apiKey.trim().isNotEmpty;

  /// Synthesizes Hindi prep guidance audio via Gnani TTS (timbre-v3.0, Shivani).
  /// Returns null on missing key, timeout, or upstream error so caller falls
  /// back cleanly to cached audio or deterministic text-only mode.
  Future<GnaniTtsResult> synthesizeHindi({
    required String text,
    String voice = 'Shivani',
    String language = 'hi-IN',
    String model = 'timbre-v3.0',
  }) async {
    if (!isConfigured) {
      stdout.writeln('[Gnani TTS] fallback reason=key_not_configured');
      return const GnaniTtsResult.fallback(reason: 'Gnani key not configured on server; using text fallback.');
    }

    final sw = Stopwatch()..start();
    try {
      final response = await _httpClient
          .post(
            ttsEndpoint,
            headers: <String, String>{
              'Content-Type': 'application/json',
              'X-API-Key-ID': _apiKey,
            },
            body: jsonEncode(<String, Object>{
              'text': text,
              'voice': voice,
              'model': model,
              'language': language,
              'audio_config': <String, Object>{
                'container': 'mp3',
                'sample_rate': 24000,
                'bitrate': '128k',
              },
            }),
          )
          .timeout(timeout);
      sw.stop();

      final contentType = (response.headers['content-type'] ?? '').toLowerCase();
      stdout.writeln(
        '[Gnani TTS] status=${response.statusCode} '
        'contentType=${contentType.isEmpty ? "unknown" : contentType} '
        'bytes=${response.bodyBytes.length} elapsedMs=${sw.elapsedMilliseconds}',
      );

      if (response.statusCode >= 200 && response.statusCode < 300 && response.bodyBytes.isNotEmpty) {
        if (contentType.contains('application/json')) {
          final decoded = jsonDecode(response.body);
          if (decoded is Map<String, dynamic>) {
            final b64 = (decoded['audioBase64'] ?? decoded['audio'] ?? '').toString().trim();
            if (b64.isNotEmpty) {
              final decodedBytes = base64Decode(b64);
              stdout.writeln('[Gnani TTS] json audio decoded bytes=${decodedBytes.length}');
              return GnaniTtsResult.success(audioBytes: decodedBytes);
            }
          }
          stdout.writeln('[Gnani TTS] fallback reason=json_without_audio');
          return const GnaniTtsResult.fallback(
            reason: 'TTS upstream returned JSON without audio payload; using fallback.',
          );
        }
        return GnaniTtsResult.success(audioBytes: response.bodyBytes);
      }

      stdout.writeln('[Gnani TTS] fallback reason=http_${response.statusCode}_or_empty');
      return GnaniTtsResult.fallback(
        reason: 'TTS upstream returned HTTP ${response.statusCode}; using fallback.',
      );
    } on TimeoutException {
      sw.stop();
      stdout.writeln('[Gnani TTS] fallback reason=timeout elapsedMs=${sw.elapsedMilliseconds}');
      return const GnaniTtsResult.fallback(reason: 'TTS request timed out (2.5s limit).');
    } catch (_) {
      sw.stop();
      // Never leak exception details that could contain headers.
      stdout.writeln('[Gnani TTS] fallback reason=exception elapsedMs=${sw.elapsedMilliseconds}');
      return const GnaniTtsResult.fallback(reason: 'TTS service unavailable; using fallback.');
    }
  }

  /// Transcribes a <=4s, 16 kHz, 16-bit mono WAV recording via Gnani STT v3.
  Future<GnaniSttResult> transcribeCorrection({
    required Uint8List audioBytes,
    String model = 'prisma-v3.0',
    String languageCode = 'indic-auto',
  }) async {
    if (!isConfigured) {
      return const GnaniSttResult.fallback(reason: 'Gnani key not configured on server.');
    }
    if (audioBytes.isEmpty) {
      return const GnaniSttResult.fallback(reason: 'Empty audio recording.');
    }

    try {
      final request = http.MultipartRequest('POST', sttEndpoint)
        ..headers['X-API-Key-ID'] = _apiKey
        ..fields['model'] = model
        ..fields['language_code'] = languageCode
        ..files.add(
          http.MultipartFile.fromBytes(
            'audio_file',
            audioBytes,
            filename: 'correction.wav',
          ),
        );

      final streamed = await _httpClient.send(request).timeout(timeout);
      final response = await http.Response.fromStream(streamed);

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          final transcript =
              (decoded['transcript'] ?? decoded['text'] ?? '').toString().trim();
          if (transcript.isNotEmpty) {
            return GnaniSttResult.success(transcript: transcript);
          }
        }
        return const GnaniSttResult.fallback(reason: 'Empty transcript received.');
      }

      return GnaniSttResult.fallback(
        reason: 'STT upstream returned HTTP ${response.statusCode}.',
      );
    } on TimeoutException {
      return const GnaniSttResult.fallback(reason: 'STT request timed out (2.5s limit).');
    } catch (_) {
      return const GnaniSttResult.fallback(reason: 'STT service unavailable.');
    }
  }
}

class GnaniTtsResult {
  const GnaniTtsResult.success({required this.audioBytes})
      : isFallback = false,
        reason = null;

  const GnaniTtsResult.fallback({required this.reason})
      : audioBytes = null,
        isFallback = true;

  final Uint8List? audioBytes;
  final bool isFallback;
  final String? reason;
}

class GnaniSttResult {
  const GnaniSttResult.success({required this.transcript})
      : isFallback = false,
        reason = null;

  const GnaniSttResult.fallback({required this.reason})
      : transcript = null,
        isFallback = true;

  final String? transcript;
  final bool isFallback;
  final String? reason;
}
