/// 纯 Dart 实现 YIN 音高检测算法。
/// 参考：de Cheveigné & Kawahara (2002) "YIN, a fundamental frequency estimator
/// for speech and music"。
///
/// 差分函数 d(tau) = Σ (x[j]-x[j+tau])²，累积均值归一化 d'(tau)，
/// 阈值 + 局部极小 + 抛物线插值。
library;

import 'dart:math' as math;
import 'dart:typed_data';

class PitchResult {
  /// 检测出的基频，0 表示无声/不可靠。
  final double frequency;

  /// 置信度 0..1（1 - d'(tau)）。
  final double probability;

  const PitchResult(this.frequency, this.probability);

  static const PitchResult silence = PitchResult(0, 0);
}

class YinPitchDetector {
  final int sampleRate;

  /// 分析帧长（差分窗口 W = frameSize/2）
  final int frameSize;

  /// YIN 阈值，越小越严格
  final double threshold;

  /// 最低检测频率（决定最大 tau）
  final double minFrequency;

  /// 最高检测频率
  final double maxFrequency;

  late final int _tauMax;
  late final int _w; // 差分窗口大小
  late final Float64List _buffer;
  late final Float64List _diff;
  late final Float64List _cmnd;

  YinPitchDetector({
    required this.sampleRate,
    this.frameSize = 2048,
    this.threshold = 0.15,
    this.minFrequency = 55.0,
    this.maxFrequency = 2200.0,
  }) {
    _w = frameSize ~/ 2;
    _tauMax = math.min(_w, (sampleRate / minFrequency).ceil());
    _buffer = Float64List(frameSize);
    _diff = Float64List(_tauMax + 1);
    _cmnd = Float64List(_tauMax + 1);
  }

  /// 检测一帧（16bit PCM）。frame 长度不足 frameSize 时右侧补零。
  PitchResult detect(Int16List frame) {
    // 1. 归一化到 [-1,1]
    for (int i = 0; i < frameSize; i++) {
      _buffer[i] = i < frame.length ? frame[i] / 32768.0 : 0.0;
    }

    // 2. 差分函数
    for (int tau = 0; tau <= _tauMax; tau++) {
      double sum = 0;
      for (int j = 0; j < _w; j++) {
        final double d = _buffer[j] - _buffer[j + tau];
        sum += d * d;
      }
      _diff[tau] = sum;
    }

    // 3. 累积均值归一化
    _cmnd[0] = 1;
    double runningSum = 0;
    for (int tau = 1; tau <= _tauMax; tau++) {
      runningSum += _diff[tau];
      _cmnd[tau] = runningSum == 0 ? 1 : _diff[tau] * tau / runningSum;
    }

    // 4. 绝对阈值：找第一个低于阈值的 tau，再下探到局部极小
    int tauEstimate = -1;
    for (int tau = 2; tau <= _tauMax; tau++) {
      if (_cmnd[tau] < threshold) {
        while (tau + 1 <= _tauMax && _cmnd[tau + 1] < _cmnd[tau]) {
          tau++;
        }
        tauEstimate = tau;
        break;
      }
    }
    if (tauEstimate == -1) {
      // 没找到：取全局最小值，若足够低也算（宽松）
      int best = 2;
      for (int tau = 3; tau <= _tauMax; tau++) {
        if (_cmnd[tau] < _cmnd[best]) best = tau;
      }
      if (_cmnd[best] < 0.5) tauEstimate = best;
    }
    if (tauEstimate <= 0) return PitchResult.silence;

    // 5. 抛物线插值精化
    final double betterTau =
        _parabolicInterpolate(tauEstimate, math.min(tauEstimate + 1, _tauMax));

    final double freq = sampleRate / betterTau;
    if (freq < minFrequency || freq > maxFrequency) {
      return PitchResult.silence;
    }
    final double probability = math.max(0.0, math.min(1.0, 1 - _cmnd[tauEstimate]));
    return PitchResult(freq, probability);
  }

  double _parabolicInterpolate(int tau, int tauPlus) {
    final int tauMinus = math.max(1, tau - 1);
    if (tauPlus == tau || tauMinus == tau) return tau.toDouble();
    final double s0 = _cmnd[tauMinus];
    final double s1 = _cmnd[tau];
    final double s2 = _cmnd[tauPlus];
    final double denom = 2 * (2 * s1 - s2 - s0);
    if (denom == 0) return tau.toDouble();
    final double delta = (s2 - s0) / denom;
    // delta 理论上在 [-1,1]
    if (delta.abs() > 1) return tau.toDouble();
    return tau + delta;
  }
}
