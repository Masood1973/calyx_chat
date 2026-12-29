import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';

Future<Source> buildWavSource(String name, Uint8List bytes) async {
  return BytesSource(bytes, mimeType: 'audio/wav');
}
