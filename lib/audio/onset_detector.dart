/// onset 判定：能量阈值 + 连续 N 帧音高稳定 → 「按下事件」。
/// 音量回落到阈值以下后再次满足条件时允许新事件（避免长音重复触发）。
library;

import 'dart:math' as math;
import 'dart:typed_data';

import '../theory/music_theory.dart';
import 'pitch_detector.dart';

class OnsetEvent {
  final int midi;
  final double frequency;
  final double probability;

  const OnsetEvent(this.midi, this.frequency, this.probability);
}

class OnsetDetector {
  /// 能量阈值（RMS，由校准页测得，默认 0.02 ≈ 16bit 振幅 655）
  double energyThreshold;

  /// 触发需要的连续稳定帧数
  final int stableFrames;

  /// 音高稳定容差（音分）
  final double centsTolerance;

  /// 最低置信度
  final double minProbability;

  bool _noteActive = false;
  int _stableCount = 0;
  double? _lastFreq;

  OnsetDetector({
    this.energyThreshold = 0.02,
    this.stableFrames = 3,
    this.centsTolerance = 60,
    this.minProbability = 0.6,
  });

  bool get noteActive => _noteActive;

  void reset() {
    _noteActive = false;
    _stableCount = 0;
    _lastFreq = null;
  }

  /// 输入一帧 + 该帧的 YIN 结果，可能返回一次按下事件。
  OnsetEvent? process(Int16List frame, PitchResult pitch) {
    final double energy = _rms(frame);

    // 能量回落 → 音符结束，允许下一次触发
    if (energy < energyThreshold) {
      if (_noteActive) {
        _noteActive = false;
        _stableCount = 0;
        _lastFreq = null;
      }
      return null;
    }

    if (pitch.probability < minProbability || pitch.frequency <= 0) {
      _stableCount = 0;
      _lastFreq = null;
      return null;
    }

    if (_lastFreq != null) {
      final double cents = (1200 * math.log(pitch.frequency / _lastFreq!) / math.ln2).abs();
      if (cents <= centsTolerance) {
        _stableCount++;
      } else {
        _stableCount = 1;
      }
    } else {
      _stableCount = 1;
    }
    _lastFreq = pitch.frequency;

    if (_stableCount >= stableFrames && !_noteActive) {
      _noteActive = true;
      final int midi = frequencyToNearestMidi(pitch.frequency);
      return OnsetEvent(midi, pitch.frequency, pitch.probability);
    }
    return null;
  }

  static double _rms(Int16List frame) {
    if (frame.isEmpty) return 0;
    double sum = 0;
    for (final int s in frame) {
      final double v = s / 32768.0;
      sum += v * v;
    }
    return math.sqrt(sum / frame.length);
  }
}
