import 'dart:typed_data';

import 'package:just_audio/just_audio.dart';

Future<Future<void> Function()?> loadBytesIntoPlayer(
  AudioPlayer player,
  Uint8List bytes, {
  required bool isWav,
}) async {
  final mimeType = isWav ? 'audio/wav' : 'audio/mpeg';
  await player.setAudioSource(
    AudioSource.uri(Uri.dataFromBytes(bytes, mimeType: mimeType)),
  );
  return null;
}
