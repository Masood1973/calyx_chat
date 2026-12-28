import 'dart:io';

String getTempAudioPath() =>
    '${Directory.systemTemp.path}${Platform.pathSeparator}calyx_voice_${DateTime.now().millisecondsSinceEpoch}.m4a';
