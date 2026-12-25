import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mess_meter_server/src/integrations/gnani_client.dart';
import 'package:mess_meter_server/src/integrations/voice_cache.dart';
import 'package:test/test.dart';

void main() {
  test('voice cache builds composite key and returns stored audio', () {
    final cache = VoiceCache();
    final key = VoiceCache.buildKey(mealId: 104, planVersion: 3);
    expect(key, '104:3:hi-IN:Shivani');

    final sample = Uint8List.fromList(<int>[1, 2, 3, 4]);
    cache.put(key, sample);
    expect(cache.get(key), sample);
  });

  test('GnaniClient falls back cleanly when key is not configured', () async {
    final client = GnaniClient(apiKey: '');
    final tts = await client.synthesizeHindi(text: 'Aaj raat 342 students...');
    expect(tts.isFallback, isTrue);
    expect(tts.audioBytes, isNull);

    final stt = await client.transcribeCorrection(audioBytes: Uint8List(4));
    expect(stt.isFallback, isTrue);
    expect(stt.transcript, isNull);
  });

  test('GnaniClient requests MP3 audio_config and returns audio bytes', () async {
    final mockBytes = Uint8List.fromList(<int>[0x49, 0x44, 0x33, 1, 2, 3]);
    final httpClient = MockClient((request) async {
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      final audioConfig = body['audio_config'] as Map<String, dynamic>;
      expect(audioConfig['container'], 'mp3');
      expect(audioConfig['sample_rate'], 24000);
      expect(audioConfig['bitrate'], '128k');
      return http.Response.bytes(
        mockBytes,
        200,
        headers: <String, String>{'content-type': 'audio/mpeg'},
      );
    });

    final client = GnaniClient(apiKey: 'test-key', httpClient: httpClient);
    final tts = await client.synthesizeHindi(text: 'Aaj raat 342 students...');
    expect(tts.isFallback, isFalse);
    expect(tts.audioBytes, mockBytes);
  });
}
