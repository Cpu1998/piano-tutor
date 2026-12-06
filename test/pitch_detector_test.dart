import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:piano_tutor/audio/onset_detector.dart';
import 'package:piano_tutor/audio/pitch_detector.dart';

/// 合成测试信号：基频 + 2 次谐波 + 白噪声
Int16List synth({
  required double freq,
  required int sampleRate,
  required int nSamples,
  double amplitude = 0.5,
  double secondHarmonic = 0.3,
  double noise = 0.01,
  int seed = 42,
}) {
  final math.Random rnd = math.Random(seed);
  final Int16List out = Int16List(nSamples);
  for (int i = 0; i < nSamples; i++) {
    final double t = i / sampleRate;
    double v = math.sin(2 * math.pi * freq * t) +
        secondHarmonic * math.sin(2 * math.pi * freq * 2 * t + 0.7);
    v = v * amplitude + noise * (rnd.nextDouble() * 2 - 1);
    out[i] = (v.clamp(-1, 1) * 32767).round();
  }
  return out;
}

Int16List silence({required int nSamples, double noise = 0.002, int seed = 7}) {
  final math.Random rnd = math.Random(seed);
  final Int16List out = Int16List(nSamples);
  for (int i = 0; i < nSamples; i++) {
    out[i] = (noise * (rnd.nextDouble() * 2 - 1) * 32767).round();
  }
  return out;
}

void main() {
  const int sampleRate = 44100;
  final YinPitchDetector yin =
      YinPitchDetector(sampleRate: sampleRate, frameSize: 2048);

  group('YIN 合成正弦', () {
    test('A4 = 440Hz ±2Hz（含谐波+噪声）', () {
      final frame = synth(freq: 440, sampleRate: sampleRate, nSamples: 2048);
      final r = yin.detect(frame);
      expect(r.probability, greaterThan(0.85));
      expect(r.frequency, closeTo(440, 2));
    });

    test('C4 = 261.63Hz ±2Hz', () {
      final frame = synth(freq: 261.63, sampleRate: sampleRate, nSamples: 2048);
      final r = yin.detect(frame);
      expect(r.probability, greaterThan(0.85));
      expect(r.frequency, closeTo(261.63, 2));
    });

    test('A2 = 110Hz（低频）', () {
      final frame = synth(freq: 110, sampleRate: sampleRate, nSamples: 2048);
      final r = yin.detect(frame);
      expect(r.frequency, closeTo(110, 3));
    });

    test('C6 = 1046.5Hz（高频）', () {
      final frame = synth(freq: 1046.5, sampleRate: sampleRate, nSamples: 2048);
      final r = yin.detect(frame);
      expect(r.frequency, closeTo(1046.5, 5));
    });

    test('E4 = 329.63Hz', () {
      final frame = synth(freq: 329.63, sampleRate: sampleRate, nSamples: 2048);
      final r = yin.detect(frame);
      expect(r.frequency, closeTo(329.63, 2));
    });

    test('静音 → 无音高', () {
      final r = yin.detect(silence(nSamples: 2048));
      expect(r.frequency, 0);
      expect(r.probability, lessThan(0.5));
    });

    test('纯噪声 → 无可靠音高', () {
      final math.Random rnd = math.Random(1);
      final Int16List frame = Int16List(2048);
      for (int i = 0; i < frame.length; i++) {
        frame[i] = ((rnd.nextDouble() * 2 - 1) * 0.5 * 32767).round();
      }
      final r = yin.detect(frame);
      expect(r.probability, lessThan(0.85));
    });
  });

  group('OnsetDetector 事件序列', () {
    test('连续 3 帧稳定 → 触发一次事件', () {
      final OnsetDetector onset = OnsetDetector(energyThreshold: 0.01, stableFrames: 3);
      final frame = synth(freq: 440, sampleRate: sampleRate, nSamples: 2048);
      final PitchResult pitch = yin.detect(frame);
      expect(onset.process(frame, pitch), isNull); // 第 1 帧计数
      expect(onset.process(frame, pitch), isNull); // 第 2 帧计数
      final ev = onset.process(frame, pitch); // 第 3 帧 → 触发
      expect(ev, isNotNull);
      expect(ev!.midi, 69);
      // 持续按住不再重复触发
      expect(onset.process(frame, pitch), isNull);
      expect(onset.process(frame, pitch), isNull);
    });

    test('能量回落后再次按键 → 允许新事件', () {
      final OnsetDetector onset = OnsetDetector(energyThreshold: 0.01, stableFrames: 3);
      final f440 = synth(freq: 440, sampleRate: sampleRate, nSamples: 2048);
      final p440 = yin.detect(f440);
      onset.process(f440, p440);
      onset.process(f440, p440);
      expect(onset.process(f440, p440)!.midi, 69);

      // 松开（静音几帧）
      final quiet = silence(nSamples: 2048);
      onset.process(quiet, const PitchResult(0, 0));
      onset.process(quiet, const PitchResult(0, 0));

      // 再弹 E4
      final f330 = synth(freq: 329.63, sampleRate: sampleRate, nSamples: 2048);
      final p330 = yin.detect(f330);
      onset.process(f330, p330);
      onset.process(f330, p330);
      final ev2 = onset.process(f330, p330);
      expect(ev2, isNotNull);
      expect(ev2!.midi, 64);
    });

    test('音高不稳定（滑音）→ 不触发', () {
      final OnsetDetector onset = OnsetDetector(energyThreshold: 0.01, stableFrames: 3);
      // 每帧频率大幅变化
      for (final f in [220.0, 440.0, 220.0, 700.0, 200.0]) {
        final frame = synth(freq: f, sampleRate: sampleRate, nSamples: 2048);
        onset.process(frame, yin.detect(frame));
      }
      // 内部状态不满足触发（无公开状态可查，用返回值验证）
      final frame = synth(freq: 440, sampleRate: sampleRate, nSamples: 2048);
      final p = yin.detect(frame);
      expect(onset.process(frame, p), isNull); // 计数重新开始
      expect(onset.process(frame, p), isNull);
      expect(onset.process(frame, p)!.midi, 69); // 稳定后才触发
    });

    test('低能量帧不触发', () {
      final OnsetDetector onset = OnsetDetector(energyThreshold: 0.5, stableFrames: 3);
      final frame = synth(
          freq: 440, sampleRate: sampleRate, nSamples: 2048, amplitude: 0.1);
      final p = yin.detect(frame);
      expect(onset.process(frame, p), isNull);
      expect(onset.process(frame, p), isNull);
      expect(onset.process(frame, p), isNull);
    });
  });
}
