import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';

import 'voice_audio_source_stub.dart'
    if (dart.library.io) 'voice_audio_source_io.dart';

/// Decodes base64 MP3 (or WAV) bytes returned by `/api/v1/voice/speak` and
/// plays them through `just_audio`.
class VoiceAudioPlayer {
  AudioPlayer? _player;
  Future<void> Function()? _cleanupPrevious;

  Future<void> playBase64(
    String audioBase64, {
    void Function(Object error)? onPlaybackError,
  }) async {
    final trimmed = audioBase64.trim();
    if (trimmed.isEmpty) {
      throw const FormatException('Empty audio payload.');
    }

    final Uint8List bytes = base64Decode(trimmed);
    if (bytes.isEmpty) {
      throw const FormatException('Decoded audio payload is empty.');
    }

    final isWav = bytes.length >= 4 &&
        bytes[0] == 0x52 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[3] == 0x46;
    final magic = bytes.length >= 4
        ? bytes
            .sublist(0, 4)
            .map((b) => b.toRadixString(16).padLeft(2, '0').toUpperCase())
            .join(' ')
        : 'short';
    debugPrint(
      '[Sunao][Audio] decoded bytes=${bytes.length} isWav=$isWav magic=$magic',
    );

    final player = _player ??= AudioPlayer();
    await player.stop();
    await _cleanupPrevious?.call();
    _cleanupPrevious = await loadBytesIntoPlayer(player, bytes, isWav: isWav);
    debugPrint('[Sunao][Audio] calling player.play()');
    unawaited(
      player.play().then((_) {
        debugPrint('[Sunao][Audio] player.play() completed');
      }).catchError((Object e) {
        debugPrint('[Sunao][Audio] player.play() error=$e');
        onPlaybackError?.call(e);
      }),
    );
  }

  Future<void> dispose() async {
    final player = _player;
    _player = null;
    if (player != null) {
      try {
        await player.stop();
      } catch (_) {}
      try {
        await player.dispose();
      } catch (_) {}
    }
    await _cleanupPrevious?.call();
    _cleanupPrevious = null;
  }
}
