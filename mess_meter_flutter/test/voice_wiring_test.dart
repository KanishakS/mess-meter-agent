import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mess_meter_flutter/app/app_controller.dart';
import 'package:mess_meter_flutter/data/http_mess_repository.dart';
import 'package:mess_meter_flutter/data/serverpod_mess_repository.dart';
import 'package:mess_meter_flutter/domain/meal_state.dart';
import 'package:mess_meter_flutter/main.dart';

void main() {
  group('Voice repository wiring & fallback', () {
    test('ServerpodMessRepository.speakPrepSheet calls voice endpoint and returns audioBase64', () async {
      final sampleB64 = base64Encode(Uint8List.fromList(<int>[0x49, 0x44, 0x33, 1, 2, 3]));
      final calls = <String>[];

      final client = MockClient((request) async {
        calls.add('${request.method} ${request.url.path}');
        if (request.url.path == '/api/v1/auth/login') {
          return http.Response(jsonEncode(<String, Object?>{'token': 'tok-123'}), 200);
        }
        if (request.url.path == '/api/v1/voice/speak') {
          expect(request.headers['Authorization'], 'Bearer tok-123');
          return http.Response(
            jsonEncode(<String, Object?>{
              'text': 'Aaj raat 342 students ke liye 42.4 kilo chawal taiyaar karni hai.',
              'audioBase64': sampleB64,
              'source': 'gnani_tts',
              'isFallback': false,
            }),
            200,
          );
        }
        return http.Response('Not found', 404);
      });

      final repo = ServerpodMessRepository(
        serverUrl: 'http://127.0.0.1:8080/',
        httpClient: client,
      );

      final res = await repo.speakPrepSheet(mealId: 104);
      expect(calls, <String>['POST /api/v1/auth/login', 'POST /api/v1/voice/speak']);
      expect(res.isFallback, isFalse);
      expect(res.source, 'gnani_tts');
      expect(res.audioBase64, sampleB64);
      expect(res.text, contains('342 students'));
    });

    test('ServerpodMessRepository.speakPrepSheet falls back to local Hindi text when server fails or audio missing', () async {
      final failingClient = MockClient((request) async {
        return http.Response('Server Error', 500);
      });
      final repoFail = ServerpodMessRepository(
        serverUrl: 'http://127.0.0.1:8080',
        httpClient: failingClient,
      );

      final failRes = await repoFail.speakPrepSheet(mealId: 104);
      expect(failRes.isFallback, isTrue);
      expect(failRes.source, 'text_fallback');
      expect(failRes.audioBase64, isNull);
      expect(failRes.text, contains('Aaj raat'));

      final textOnlyClient = MockClient((request) async {
        if (request.url.path == '/api/v1/auth/login') {
          return http.Response(jsonEncode(<String, Object?>{'token': 'tok'}), 200);
        }
        return http.Response(
          jsonEncode(<String, Object?>{
            'text': 'Aaj raat 342 students ke liye server Hindi script.',
            'audioBase64': null,
            'source': 'text_fallback',
            'isFallback': true,
            'notice': 'Gnani key not configured',
          }),
          200,
        );
      });
      final repoTextOnly = ServerpodMessRepository(
        serverUrl: 'http://127.0.0.1:8080',
        httpClient: textOnlyClient,
      );
      final textRes = await repoTextOnly.speakPrepSheet(mealId: 104);
      expect(textRes.isFallback, isTrue);
      expect(textRes.audioBase64, isNull);
      expect(textRes.text, 'Aaj raat 342 students ke liye server Hindi script.');
    });

    test('HttpMessRepository.speakPrepSheet preserves audioBase64 and falls back cleanly on error', () async {
      final sampleB64 = base64Encode(<int>[0xFF, 0xFB, 0x90, 0x00]);
      final okClient = MockClient((request) async {
        return http.Response(
          jsonEncode(<String, Object?>{
            'text': 'Aaj raat 342 students ke liye.',
            'audioBase64': sampleB64,
            'source': 'gnani_tts',
            'isFallback': false,
          }),
          200,
        );
      });
      final okRepo = HttpMessRepository(baseUrl: 'http://127.0.0.1:8080', client: okClient);
      final okRes = await okRepo.speakPrepSheet(mealId: 104);
      expect(okRes.audioBase64, sampleB64);
      expect(okRes.isFallback, isFalse);

      final errClient = MockClient((_) async => throw Exception('offline'));
      final errRepo = HttpMessRepository(baseUrl: 'http://127.0.0.1:8080', client: errClient);
      final errRes = await errRepo.speakPrepSheet(mealId: 104);
      expect(errRes.isFallback, isTrue);
      expect(errRes.text, contains('Aaj raat'));
    });
  });

  group('Kitchen Sunao flow', () {
    testWidgets('plays audioBase64 and shows Hindi text on Kitchen screen', (tester) async {
      final sampleB64 = base64Encode(<int>[0x49, 0x44, 0x33, 10, 20]);
      String? playedAudioBase64;

      final client = MockClient((request) async {
        if (request.url.path == '/api/v1/auth/login') {
          return http.Response(jsonEncode(<String, Object?>{'token': 'tok'}), 200);
        }
        if (request.url.path == '/api/v1/voice/speak') {
          return http.Response(
            jsonEncode(<String, Object?>{
              'text': 'Aaj raat 342 students ke liye 42.4 kilo chawal, 18.1 kilo dal aur 25.0 kilo sabzi taiyaar karni hai.',
              'audioBase64': sampleB64,
              'source': 'gnani_tts',
              'isFallback': false,
            }),
            200,
          );
        }
        return http.Response('{}', 404);
      });

      final controller = AppController(
        repository: ServerpodMessRepository(
          serverUrl: 'http://127.0.0.1:8080',
          httpClient: client,
        ),
        onPlayAudioBase64: (b64) async {
          playedAudioBase64 = b64;
        },
      );

      await tester.pumpWidget(MessMeterApp(controller: controller));
      await tester.pumpAndSettle();

      unawaited(controller.login(UserRole.kitchen));
      await tester.pumpAndSettle();

      final sunaoBtn = find.text('Sunao');
      expect(sunaoBtn, findsOneWidget);
      await tester.ensureVisible(sunaoBtn);
      await tester.pumpAndSettle();
      await tester.tap(sunaoBtn);
      await tester.pumpAndSettle();

      expect(playedAudioBase64, sampleB64);
      expect(
        find.textContaining('42.4 kilo chawal'),
        findsOneWidget,
      );
      expect(controller.voiceError, isNull);
    });

    testWidgets('still shows Hindi text if audio playback fails', (tester) async {
      final sampleB64 = base64Encode(<int>[0x49, 0x44, 0x33, 10, 20]);

      final client = MockClient((request) async {
        if (request.url.path == '/api/v1/auth/login') {
          return http.Response(jsonEncode(<String, Object?>{'token': 'tok'}), 200);
        }
        return http.Response(
          jsonEncode(<String, Object?>{
            'text': 'Aaj raat 342 students ke liye Hindi fallback text.',
            'audioBase64': sampleB64,
            'source': 'gnani_tts',
            'isFallback': false,
          }),
          200,
        );
      });

      final controller = AppController(
        repository: ServerpodMessRepository(
          serverUrl: 'http://127.0.0.1:8080',
          httpClient: client,
        ),
        onPlayAudioBase64: (_) async {
          throw StateError('No audio device');
        },
      );

      await tester.pumpWidget(MessMeterApp(controller: controller));
      await tester.pumpAndSettle();

      unawaited(controller.login(UserRole.kitchen));
      await tester.pumpAndSettle();

      final sunaoBtn = find.text('Sunao');
      await tester.ensureVisible(sunaoBtn);
      await tester.pumpAndSettle();
      await tester.tap(sunaoBtn);
      await tester.pumpAndSettle();

      expect(find.text('Aaj raat 342 students ke liye Hindi fallback text.'), findsOneWidget);
      expect(find.textContaining('Audio playback unavailable'), findsOneWidget);
    });
  });
}
