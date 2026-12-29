import 'dart:math' as math;
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

class SoundService {
  SoundService._();

  static final SoundService instance = SoundService._();

  final AudioPlayer _recvPlayer = AudioPlayer(playerId: 'calyx_msg_recv');
  final AudioPlayer _sentPlayer = AudioPlayer(playerId: 'calyx_msg_sent');
  final AudioPlayer _ringPlayer = AudioPlayer(playerId: 'calyx_ring');
  bool _ringing = false;
  bool _fxModeConfigured = false;

  Uint8List? _msgReceivedWav;
  Uint8List? _msgSentWav;
  Uint8List? _incomingRingWav;
  Uint8List? _outgoingRingWav;

  Future<void> _ensureFxMode() async {
    if (_fxModeConfigured) return;
    _fxModeConfigured = true;
    if (!kIsWeb) {
      try {
        await _recvPlayer.setPlayerMode(PlayerMode.lowLatency);
        await _sentPlayer.setPlayerMode(PlayerMode.lowLatency);
      } catch (_) {}
    }
  }

  /// Modern iOS "Rebound"-inspired crisp marimba/glassy 2-note message chime.
  Future<void> playMessageReceived() async {
    try {
      await _ensureFxMode();
      _msgReceivedWav ??= _buildHarmonicWav(
        notes: const <_HarmonicNote>[
          _HarmonicNote(
            startMs: 0,
            durationMs: 260,
            freq: 1174.66, // D6
            volume: 0.55,
            decayRate: 10.0,
          ),
          _HarmonicNote(
            startMs: 95,
            durationMs: 380,
            freq: 1760.00, // A6
            volume: 0.58,
            decayRate: 8.0,
          ),
        ],
        totalMs: 550,
      );
      await _recvPlayer.setVolume(1.0);
      await _recvPlayer.setReleaseMode(ReleaseMode.stop);
      await _recvPlayer.play(
        BytesSource(_msgReceivedWav!, mimeType: 'audio/wav'),
      );
    } catch (_) {}
  }

  /// Soft modern iOS-style marimba tap when sending a message.
  Future<void> playMessageSent() async {
    try {
      await _ensureFxMode();
      _msgSentWav ??= _buildHarmonicWav(
        notes: const <_HarmonicNote>[
          _HarmonicNote(
            startMs: 0,
            durationMs: 110,
            freq: 880.00, // A5
            volume: 0.42,
            decayRate: 22.0,
          ),
          _HarmonicNote(
            startMs: 35,
            durationMs: 140,
            freq: 1318.51, // E6
            volume: 0.40,
            decayRate: 20.0,
          ),
        ],
        totalMs: 240,
      );
      await _sentPlayer.setVolume(1.0);
      await _sentPlayer.setReleaseMode(ReleaseMode.stop);
      await _sentPlayer.play(BytesSource(_msgSentWav!, mimeType: 'audio/wav'));
    } catch (_) {}
  }

  /// Modern iOS "Reflection"-inspired warm marimba arpeggio ringtone.
  Future<void> startIncomingRingtone() async {
    try {
      if (_ringing) return;
      _ringing = true;
      _incomingRingWav ??= _buildHarmonicWav(
        notes: const <_HarmonicNote>[
          // Phrase 1
          _HarmonicNote(
            startMs: 0,
            durationMs: 240,
            freq: 587.33,
            volume: 0.42,
            decayRate: 9.0,
          ), // D5
          _HarmonicNote(
            startMs: 135,
            durationMs: 240,
            freq: 880.00,
            volume: 0.45,
            decayRate: 9.0,
          ), // A5
          _HarmonicNote(
            startMs: 270,
            durationMs: 260,
            freq: 783.99,
            volume: 0.42,
            decayRate: 8.5,
          ), // G5
          _HarmonicNote(
            startMs: 405,
            durationMs: 360,
            freq: 1174.66,
            volume: 0.48,
            decayRate: 7.0,
          ), // D6
          _HarmonicNote(
            startMs: 560,
            durationMs: 260,
            freq: 880.00,
            volume: 0.40,
            decayRate: 9.0,
          ), // A5
          _HarmonicNote(
            startMs: 700,
            durationMs: 420,
            freq: 1046.50,
            volume: 0.45,
            decayRate: 6.5,
          ), // C6
          // Phrase 2
          _HarmonicNote(
            startMs: 1180,
            durationMs: 240,
            freq: 587.33,
            volume: 0.42,
            decayRate: 9.0,
          ), // D5
          _HarmonicNote(
            startMs: 1315,
            durationMs: 240,
            freq: 880.00,
            volume: 0.45,
            decayRate: 9.0,
          ), // A5
          _HarmonicNote(
            startMs: 1450,
            durationMs: 260,
            freq: 1174.66,
            volume: 0.45,
            decayRate: 8.0,
          ), // D6
          _HarmonicNote(
            startMs: 1585,
            durationMs: 480,
            freq: 1318.51,
            volume: 0.48,
            decayRate: 6.0,
          ), // E6
        ],
        totalMs: 2850,
      );
      await _ringPlayer.stop();
      await _ringPlayer.setVolume(1.0);
      await _ringPlayer.setReleaseMode(ReleaseMode.loop);
      await _ringPlayer.play(
        BytesSource(_incomingRingWav!, mimeType: 'audio/wav'),
      );
    } catch (_) {
      _ringing = false;
    }
  }

  /// Soft dual-tone outgoing ringback while waiting for the other person to answer.
  Future<void> startOutgoingRingtone() async {
    try {
      if (_ringing) return;
      _ringing = true;
      _outgoingRingWav ??= _buildHarmonicWav(
        notes: const <_HarmonicNote>[
          _HarmonicNote(
            startMs: 0,
            durationMs: 850,
            freq: 440,
            freq2: 480,
            volume: 0.28,
            decayRate: 0.4,
            pureTone: true,
          ),
        ],
        totalMs: 2600,
      );
      await _ringPlayer.stop();
      await _ringPlayer.setVolume(1.0);
      await _ringPlayer.setReleaseMode(ReleaseMode.loop);
      await _ringPlayer.play(
        BytesSource(_outgoingRingWav!, mimeType: 'audio/wav'),
      );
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

  Uint8List _buildHarmonicWav({
    required List<_HarmonicNote> notes,
    required int totalMs,
  }) {
    const int sampleRate = 22050;
    final int totalSamples = (sampleRate * totalMs) ~/ 1000;
    final Float64List mix = Float64List(totalSamples);

    for (final _HarmonicNote n in notes) {
      final int startSample = (sampleRate * n.startMs) ~/ 1000;
      final int noteSamples = (sampleRate * n.durationMs) ~/ 1000;
      final int attackSamples = math.min(noteSamples ~/ 8, 180);
      final int releaseSamples = math.min(noteSamples ~/ 4, 300);

      for (int i = 0; i < noteSamples; i++) {
        final int idx = startSample + i;
        if (idx >= totalSamples) break;
        final double t = i / sampleRate;

        double wave;
        if (n.pureTone) {
          wave = math.sin(2 * math.pi * n.freq * t);
          if (n.freq2 > 0) {
            wave = (wave + math.sin(2 * math.pi * n.freq2 * t)) * 0.5;
          }
        } else {
          // Warm marimba/glassy chime overtones
          wave =
              0.72 * math.sin(2 * math.pi * n.freq * t) +
              0.21 * math.sin(2 * math.pi * (n.freq * 2.0) * t) +
              0.07 * math.sin(2 * math.pi * (n.freq * 3.0) * t);
        }

        double env = math.exp(-n.decayRate * t);
        if (i < attackSamples) {
          env *= i / attackSamples;
        }
        if (i > noteSamples - releaseSamples) {
          env *= (noteSamples - i) / releaseSamples;
        }
        mix[idx] += wave * n.volume * env;
      }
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

    for (int i = 0; i < totalSamples; i++) {
      final double clamped = mix[i].clamp(-0.95, 0.95);
      final int pcm = (clamped * 32767).round().clamp(-32768, 32767);
      header.setInt16(44 + i * 2, pcm, Endian.little);
    }
    return header.buffer.asUint8List();
  }
}

class _HarmonicNote {
  const _HarmonicNote({
    required this.startMs,
    required this.durationMs,
    required this.freq,
    this.freq2 = 0,
    required this.volume,
    required this.decayRate,
    this.pureTone = false,
  });

  final int startMs;
  final int durationMs;
  final double freq;
  final double freq2;
  final double volume;
  final double decayRate;
  final bool pureTone;
}
