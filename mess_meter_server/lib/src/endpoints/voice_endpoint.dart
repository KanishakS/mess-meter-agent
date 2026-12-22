import 'dart:typed_data';
import 'package:serverpod/serverpod.dart';
import '../integrations/gnani_client.dart';
import '../integrations/voice_cache.dart';
import 'mess_store.dart';

/// Feature endpoint: server-side Gnani TTS ("Sunao") & STT ("Bol Ke Sudhaaro").
///
/// SECURITY RULE: Gnani API key is read strictly from `session.passwords['gnaniApiKey']`
/// (Serverpod Cloud secret or local git-ignored `config/passwords.yaml`).
/// Never logged, never exposed to Flutter.
class VoiceEndpoint extends Endpoint {
  final AuthoritativeMessStore _store = AuthoritativeMessStore.instance;
  final VoiceCache _cache = VoiceCache();

  Future<Map<String, Object?>> speakPrepSheet(
    Session session,
    int mealId, {
    String language = 'hi-IN',
    String voice = 'Shivani',
  }) async {
    final prepSheet = _store.getPrepSheet(mealId);
    final cacheKey = VoiceCache.buildKey(
      mealId: mealId,
      planVersion: prepSheet.planVersion,
      language: language,
      voice: voice,
    );

    final cached = _cache.get(cacheKey);
    if (cached != null) {
      return <String, Object?>{
        'text': prepSheet.spokenHindiLine,
        'audioBytes': cached,
        'source': 'cache',
        'isFallback': false,
      };
    }

    final apiKey = session.passwords['gnaniApiKey'] ?? '';
    final client = GnaniClient(apiKey: apiKey);
    final result = await client.synthesizeHindi(
      text: prepSheet.spokenHindiLine,
      voice: voice,
      language: language,
    );

    if (!result.isFallback && result.audioBytes != null) {
      _cache.put(cacheKey, result.audioBytes!);
      return <String, Object?>{
        'text': prepSheet.spokenHindiLine,
        'audioBytes': result.audioBytes,
        'source': 'gnani_tts',
        'isFallback': false,
      };
    }

    return <String, Object?>{
      'text': prepSheet.spokenHindiLine,
      'audioBytes': null,
      'source': 'text_fallback',
      'isFallback': true,
      'reason': result.reason,
    };
  }

  /// Transcribes <=4s WAV bytes via Gnani STT and creates a proposal ONLY.
  /// Never mutates the meal plan until [confirmCorrection] is explicitly called.
  Future<VoiceProposalDto> transcribeCorrection(
    Session session,
    int mealId,
    Uint8List audioBytes, {
    String? fallbackTranscriptForDemo,
  }) async {
    final apiKey = session.passwords['gnaniApiKey'] ?? '';
    final client = GnaniClient(apiKey: apiKey);
    final stt = await client.transcribeCorrection(audioBytes: audioBytes);

    final transcript = stt.transcript ?? fallbackTranscriptForDemo ?? '';
    return _store.createVoiceProposal(
      mealId: mealId,
      transcript: transcript,
    );
  }

  /// Applies a previously created voice proposal exactly once.
  Future<MealSnapshotDto> confirmCorrection(
    Session session,
    String proposalId,
  ) async {
    return _store.confirmVoiceProposal(proposalId);
  }
}
