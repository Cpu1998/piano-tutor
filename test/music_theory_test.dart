import 'package:flutter_test/flutter_test.dart';
import 'package:piano_tutor/theory/music_theory.dart';
import 'package:piano_tutor/theory/staff_layout.dart';

void main() {
  group('midi ↔ 音名', () {
    test('C4 = 60, A4 = 69, C8 = 108', () {
      expect(NoteInfo(0, 4).midi, 60);
      expect(NoteInfo(5, 4).midi, 69);
      expect(NoteInfo(0, 8).midi, 108);
    });

    test('midiToNote 往返一致（自然音）', () {
      for (final midi in [60, 62, 64, 65, 67, 69, 71, 72, 55, 48, 21, 108]) {
        final note = midiToNote(midi, preferSharp: false);
        expect(note.midi, midi, reason: 'midi=$midi note=${note.name}');
      }
    });

    test('等音拼写：61 = C#4（升）/ Db4（降）', () {
      expect(midiToNote(61).name, 'C#4');
      final flat = midiToNote(61, preferSharp: false);
      expect(flat.name, 'Db4');
      expect(flat.midi, 61);
    });

    test('G#4 = 68, D#5 = 75', () {
      expect(NoteInfo(4, 4, alter: 1).midi, 68);
      expect(midiToNote(75).name, 'D#5');
    });
  });

  group('谱号音位双向', () {
    test('高音谱号：E4 一线，F5 五线，中央 C4 下加一线', () {
      expect(staffStepOfDiatonic(NoteInfo(2, 4).diatonic, Clef.treble), 0); // E4 线1
      expect(staffStepOfDiatonic(NoteInfo(3, 5).diatonic, Clef.treble), 8); // F5 线5
      expect(staffStepOfDiatonic(NoteInfo(0, 4).diatonic, Clef.treble), -2); // C4 加线
      expect(staffStepOfDiatonic(NoteInfo(4, 4).diatonic, Clef.treble), 2); // G4 线2
    });

    test('低音谱号：G2 一线，A3 五线，中央 C4 上加一线', () {
      expect(staffStepOfDiatonic(NoteInfo(4, 2).diatonic, Clef.bass), 0); // G2 线1
      expect(staffStepOfDiatonic(NoteInfo(5, 3).diatonic, Clef.bass), 8); // A3 线5
      expect(staffStepOfDiatonic(NoteInfo(0, 4).diatonic, Clef.bass), 10); // C4 上加线
      expect(staffStepOfDiatonic(NoteInfo(3, 3).diatonic, Clef.bass), 6); // F3 线4
    });

    test('L4 课程范围：G2..A3 都在低音谱舒适区', () {
      for (final n in [NoteInfo(4, 2), NoteInfo(5, 2), NoteInfo(0, 3), NoteInfo(5, 3)]) {
        expect(isComfortableOnClef(n.diatonic, Clef.bass), isTrue,
            reason: n.name);
      }
    });

    test('bestClefForDiatonic 分流', () {
      expect(bestClefForDiatonic(NoteInfo(0, 4).diatonic), Clef.treble);
      expect(bestClefForDiatonic(NoteInfo(6, 3).diatonic), Clef.bass); // B3
      expect(bestClefForDiatonic(NoteInfo(2, 5).diatonic), Clef.treble);
    });
  });

  group('加线', () {
    test('C4 高音谱号：1 条下加线（step -2）', () {
      expect(ledgerLineSteps(-2), [-2]);
    });
    test('A5 高音谱号：step 12 → 加线 [10, 12]', () {
      expect(ledgerLineSteps(12), [10, 12]);
    });
    test('谱表内无加线', () {
      expect(ledgerLineSteps(3), isEmpty);
      expect(ledgerLineSteps(8), isEmpty);
    });
  });

  group('频率与音分', () {
    test('A4 = 440Hz', () {
      expect(midiToFrequency(69), closeTo(440, 0.001));
    });
    test('C4 ≈ 261.63Hz', () {
      expect(midiToFrequency(60), closeTo(261.63, 0.01));
    });
    test('频率 → 最近 midi', () {
      expect(frequencyToNearestMidi(440), 69);
      expect(frequencyToNearestMidi(261.63), 60);
      expect(frequencyToNearestMidi(87.31), 41); // F2
    });
    test('音分偏差：441Hz 对 A4 约 +3.9 音分', () {
      expect(centsFromNearestMidi(441), closeTo(3.93, 0.1));
    });
    test('centsBetween 对称（f1 相对 f2）', () {
      expect(centsBetween(880, 440), closeTo(1200, 0.01));
      expect(centsBetween(440, 880), closeTo(-1200, 0.01));
    });
  });

  group('等音与键盘', () {
    test('等音 = 同 midi', () {
      expect(isEnharmonic(61, 61), isTrue);
    });
    test('isWhiteKey', () {
      expect(isWhiteKey(60), isTrue);
      expect(isWhiteKey(61), isFalse);
      expect(isWhiteKey(108), isTrue);
    });
    test('白键总数 52', () {
      expect(totalWhiteKeys, 52);
    });
    test('采样文件名（黑键降号命名）', () {
      expect(midiToSampleAsset(60), 'samples/C4.mp3');
      expect(midiToSampleAsset(61), 'samples/Db4.mp3');
      expect(midiToSampleAsset(75), 'samples/Eb5.mp3');
      expect(midiToSampleAsset(68), 'samples/Ab4.mp3');
    });
  });

  group('staff_layout 几何', () {
    const StaffGeometry g = StaffGeometry(lineSpacing: 12, topLineY: 24);
    test('线距与 y 坐标', () {
      expect(g.halfStep, 6);
      expect(g.yOfStep(8), 24); // 顶线
      expect(g.yOfStep(0), 24 + 4 * 12); // 底线 = 顶线 + 4 线距
      expect(g.yOfStep(4), 24 + 24); // 中线
    });
    test('step 每 +1 上移半线距', () {
      expect(g.yOfStep(2) - g.yOfStep(3), 6);
    });
    test('大谱表布局：低音谱底线在高位谱下方', () {
      final layout = GrandStaffLayout.standard(lineSpacing: 12, trebleTop: 24);
      expect(layout.bass.bottomLineY,
          greaterThan(layout.treble.bottomLineY));
      // 中央 C4 在高音谱表（下加一线）
      final nl = layout.layoutOfDiatonic(NoteInfo(0, 4).diatonic);
      expect(nl.clef, Clef.treble);
      expect(nl.staffStep, -2);
      // C3 走低音谱表（B2、D3 线之间 = step 3）
      final nl2 = layout.layoutOfDiatonic(NoteInfo(0, 3).diatonic);
      expect(nl2.clef, Clef.bass);
      expect(nl2.staffStep, 3);
    });
  });
}
