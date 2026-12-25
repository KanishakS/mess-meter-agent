import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';

Future<Future<void> Function()?> loadBytesIntoPlayer(
  AudioPlayer player,
  Uint8List bytes, {
  required bool isWav,
}) async {
  final ext = isWav ? 'wav' : 'mp3';
  final tempDir = Directory.systemTemp;
  final file = File(
    '${tempDir.path}${Platform.pathSeparator}'
    'mess_meter_sunao_${DateTime.now().microsecondsSinceEpoch}.$ext',
  );
  debugPrint('[Sunao][AudioIO] tempDir=${tempDir.path} file=${file.path} bytes=${bytes.length}');
  await file.writeAsBytes(bytes, flush: true);
  final duration = await player.setFilePath(file.path);
  debugPrint('[Sunao][AudioIO] setFilePath duration=$duration');
  return () async {
    try {
      if (await file.exists()) {
        await file.delete();
      }
    } catch (_) {}
  };
}
