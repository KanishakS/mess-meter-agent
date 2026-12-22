import 'dart:typed_data';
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
}
