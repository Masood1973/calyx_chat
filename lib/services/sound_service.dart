import 'dart:math' as math;
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';

class SoundService {
  SoundService._();

  static final SoundService instance = SoundService._();

  final AudioPlayer _fxPlayer = AudioPlayer();
  final AudioPlayer _ringPlayer = AudioPlayer();
  bool _ringing = false;

  Uint8List? _msgReceivedWav;
  Uint8List? _msgSentWav;
  Uint8List? _incomingRingWav;
  Uint8List? _outgoingRingWav;

  Future<void> playMessageReceived() async {
    try {
      _msgReceivedWav ??= _buildMultiToneWav(
        segments: const <_ToneSegment>[
          _ToneSegment(freq1: 880, durationMs: 95, volume: 0.25),
          _ToneSegment(freq1: 1174.66, durationMs: 140, volume: 0.28),
        ],
      );
      await _fxPlayer.stop();
      await _fxPlayer.setReleaseMode(ReleaseMode.stop);
      await _fxPlayer.play(BytesSource(_msgReceivedWav!));
    } catch (_) {}
  }

  Future<void> playMessageSent() async {
    try {
      _msgSentWav ??= _buildMultiToneWav(
        segments: const <_ToneSegment>[
          _ToneSegment(freq1: 660, durationMs: 65, volume: 0.16),
        ],
      );
      await _fxPlayer.stop();
      await _fxPlayer.setReleaseMode(ReleaseMode.stop);
      await _fxPlayer.play(BytesSource(_msgSentWav!));
    } catch (_) {}
  }

  Future<void> startIncomingRingtone() async {
    try {
      if (_ringing) return;
      _ringing = true;
      _incomingRingWav ??= _buildMultiToneWav(
        segments: const <_ToneSegment>[
          _ToneSegment(
            freq1: 784,
            freq2: 987.77,
            durationMs: 220,
            volume: 0.30,
          ),
          _ToneSegment(freq1: 0, durationMs: 70, volume: 0),
          _ToneSegment(
            freq1: 987.77,
            freq2: 1174.66,
            durationMs: 260,
            volume: 0.32,
          ),
          _ToneSegment(freq1: 0, durationMs: 120, volume: 0),
          _ToneSegment(
            freq1: 784,
            freq2: 987.77,
            durationMs: 220,
            volume: 0.28,
          ),
          _ToneSegment(freq1: 0, durationMs: 1300, volume: 0),
        ],
      );
      await _ringPlayer.stop();
      await _ringPlayer.setReleaseMode(ReleaseMode.loop);
      await _ringPlayer.play(BytesSource(_incomingRingWav!));
    } catch (_) {
      _ringing = false;
    }
  }

  Future<void> startOutgoingRingtone() async {
    try {
      if (_ringing) return;
      _ringing = true;
      _outgoingRingWav ??= _buildMultiToneWav(
        segments: const <_ToneSegment>[
          _ToneSegment(freq1: 440, freq2: 480, durationMs: 850, volume: 0.22),
          _ToneSegment(freq1: 0, durationMs: 1750, volume: 0),
        ],
      );
      await _ringPlayer.stop();
      await _ringPlayer.setReleaseMode(ReleaseMode.loop);
      await _ringPlayer.play(BytesSource(_outgoingRingWav!));
    } catch (_) {
      _ringing = false;
    }
  }

  Future<void> stopRingtone() async {
    _ringing = false;
    try {
      await _ringPlayer.stop();
    } catch (_) {}
  }

  Uint8List _buildMultiToneWav({required List<_ToneSegment> segments}) {
    const int sampleRate = 22050;
    int totalSamples = 0;
    for (final _ToneSegment s in segments) {
      totalSamples += (sampleRate * s.durationMs) ~/ 1000;
    }
    final int dataBytes = totalSamples * 2;
    final ByteData header = ByteData(44 + dataBytes);

    // RIFF header
    header.setUint32(0, 0x52494646, Endian.big); // "RIFF"
    header.setUint32(4, 36 + dataBytes, Endian.little);
    header.setUint32(8, 0x57415645, Endian.big); // "WAVE"
    header.setUint32(12, 0x666D7420, Endian.big); // "fmt "
    header.setUint32(16, 16, Endian.little); // PCM
    header.setUint16(20, 1, Endian.little); // AudioFormat = 1
    header.setUint16(22, 1, Endian.little); // Mono
    header.setUint32(24, sampleRate, Endian.little);
    header.setUint32(28, sampleRate * 2, Endian.little);
    header.setUint16(32, 2, Endian.little);
    header.setUint16(34, 16, Endian.little);
    header.setUint32(36, 0x64617461, Endian.big); // "data"
    header.setUint32(40, dataBytes, Endian.little);

    int sampleIndex = 0;
    for (final _ToneSegment seg in segments) {
      final int count = (sampleRate * seg.durationMs) ~/ 1000;
      final int fadeSamples = math.min(count ~/ 5, 220);
      for (int i = 0; i < count; i++) {
        double amp = 0;
        if (seg.freq1 > 0 && seg.volume > 0) {
          final double t = i / sampleRate;
          double wave = math.sin(2 * math.pi * seg.freq1 * t);
          if (seg.freq2 > 0) {
            wave = (wave + math.sin(2 * math.pi * seg.freq2 * t)) * 0.5;
          }
          double env = 1.0;
          if (i < fadeSamples) {
            env = i / fadeSamples;
          } else if (i > count - fadeSamples) {
            env = (count - i) / fadeSamples;
          }
          amp = wave * seg.volume * env;
        }
        final int pcm = (amp * 32767).round().clamp(-32768, 32767);
        header.setInt16(44 + sampleIndex * 2, pcm, Endian.little);
        sampleIndex++;
      }
    }
    return header.buffer.asUint8List();
  }
}

class _ToneSegment {
  const _ToneSegment({
    required this.freq1,
    this.freq2 = 0,
    required this.durationMs,
    required this.volume,
  });

  final double freq1;
  final double freq2;
  final int durationMs;
  final double volume;
}
