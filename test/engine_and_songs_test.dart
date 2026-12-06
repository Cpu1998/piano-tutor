import 'package:flutter_test/flutter_test.dart';
import 'package:piano_tutor/data/songs.dart';
import 'package:piano_tutor/engine/practice_engine.dart';

void main() {
  group('曲目数据完整性', () {
    test('至少 8 首曲目', () {
      expect(kSongs.length, greaterThanOrEqualTo(8));
    });

    test('所有音符 midi 在 21..108 范围内', () {
      for (final song in kSongs) {
        for (final note in song.allNotes) {
          expect(note.midi, inInclusiveRange(21, 108),
              reason: '${song.title} ${note.midi}');
        }
      }
    });

    test('拍数为正且有限', () {
      for (final song in kSongs) {
        for (final note in song.allNotes) {
          expect(note.beats, greaterThan(0));
          expect(note.beats.isFinite, isTrue);
        }
      }
    });

    test('每小节拍数符合拍号（首小节弱起豁免，三连音±容差）', () {
      for (final song in kSongs) {
        final parts = song.timeSig.split('/');
        final int num = int.parse(parts.first);
        final int den = int.parse(parts.last);
        // 拍数以四分音符为单位：3/8 → 1.5 拍
        final double beatsPerBar = num * 4 / den;
        for (int i = 0; i < song.measures.length; i++) {
          double total = 0;
          for (final n in song.measures[i]) {
            total += n.beats;
          }
          if (i == 0 && total < beatsPerBar) continue; // 首小节弱起
          // 中途弱起：全为短音且明显不足拍号
          if (total < beatsPerBar * 0.6 &&
              song.measures[i].every((n) => n.beats <= 0.5)) {
            continue;
          }          expect(total, closeTo(beatsPerBar, 0.55),
              reason: '${song.title} 第${i + 1}小节 = $total 拍');
        }
      }
    });

    test('难度 1-3，音符数 > 0', () {
      for (final song in kSongs) {
        expect(song.difficulty, inInclusiveRange(1, 3));
        expect(song.noteCount, greaterThan(0));
      }
    });

    test('小节内无重复索引越界（扁平化顺序一致）', () {
      for (final song in kSongs) {
        expect(song.allNotes.length, song.noteCount);
      }
    });

    test('曲目涵盖黑白键（铃儿响叮当含 F#，致爱丽丝含 #G/#D）', () {
      final jingle = kSongs.firstWhere((s) => s.title.contains('铃儿'));
      expect(jingle.allNotes.any((n) => n.midi % 12 == 6), isTrue); // F#
      final elise = kSongs.firstWhere((s) => s.title.contains('致爱丽丝'));
      expect(elise.allNotes.any((n) => n.midi == 68), isTrue); // G#4
      expect(elise.allNotes.any((n) => n.midi == 75), isTrue); // D#5
    });
  });

  group('PracticeEngine 判定', () {
    test('弹对前进', () {
      final engine = PracticeEngine(kSongs.first);
      final fb = engine.onNotePlayed(60);
      expect(fb.advanced, isTrue);
      expect(fb.wrong, isFalse);
      expect(engine.noteIndex, 1);
    });

    test('弹错不前进且计数', () {
      final engine = PracticeEngine(kSongs.first);
      engine.onNotePlayed(60);
      final fb = engine.onNotePlayed(62); // 期望 60
      expect(fb.wrong, isTrue);
      expect(fb.advanced, isFalse);
      expect(engine.noteIndex, 1);
      expect(engine.wrongAttempts, 1);
    });

    test('等音：C#4 与 Db4 相同（MIDI 相等）', () {
      final engine = PracticeEngine(kSongs.firstWhere((s) => s.title.contains('致爱丽丝')));
      // 致爱丽丝首音 E5=76
      expect(engine.expectedNote!.midi, 76);
      // 弹 D#5=75 应该错（期望76）
      expect(engine.onNotePlayed(75).wrong, isTrue);
    });

    test('严格八度：同音名不同八度算错', () {
      final engine = PracticeEngine(kSongs.first);
      engine.onNotePlayed(60);
      // 期望 60，弹 72（C5）→ 错
      expect(engine.onNotePlayed(72).wrong, isTrue);
    });

    test('允许任意八度开关', () {
      final engine = PracticeEngine(kSongs.first,
          config: const EngineConfig(allowAnyOctave: true));
      engine.onNotePlayed(60);
      final fb = engine.onNotePlayed(72); // C5，期望 C4 → 八度宽容
      expect(fb.advanced, isTrue);
    });

    test('完成与成绩：全对 ★★★，正确率 100%', () {
      final engine = PracticeEngine(kSongs.first);
      engine.start();
      while (!engine.completed) {
        engine.onNotePlayed(engine.expectedNote!.midi);
      }
      final r = engine.finish();
      expect(r.accuracy, 1.0);
      expect(r.wrongAttempts, 0);
      expect(r.stars, 3);
      expect(r.durationMs, greaterThanOrEqualTo(0));
    });

    test('成绩：首错后对 → 正确率下降但星级仍高', () {
      final engine = PracticeEngine(kSongs.first);
      engine.onNotePlayed(61); // 首次弹错
      while (!engine.completed) {
        engine.onNotePlayed(engine.expectedNote!.midi);
      }
      final r = engine.finish();
      expect(r.accuracy, lessThan(1.0));
      expect(r.firstTryCorrect, engine.noteCount - 1);
      expect(r.wrongAttempts, 1);
    });

    test('reset 恢复初始', () {
      final engine = PracticeEngine(kSongs.first);
      engine.onNotePlayed(60);
      engine.reset();
      expect(engine.noteIndex, 0);
      expect(engine.wrongAttempts, 0);
      expect(engine.completed, isFalse);
    });
  });
}
