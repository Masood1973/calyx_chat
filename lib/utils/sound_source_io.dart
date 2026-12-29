import 'dart:io';
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';

Future<Source> buildWavSource(String name, Uint8List bytes) async {
  final File file = File(
    '${Directory.systemTemp.path}${Platform.pathSeparator}calyx_tone_$name.wav',
  );
  if (!await file.exists() || await file.length() != bytes.length) {
    await file.writeAsBytes(bytes, flush: true);
  }
  return DeviceFileSource(file.path);
}
