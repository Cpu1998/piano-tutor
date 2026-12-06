/// 乐理核心：MIDI 编号 ↔ 音名 ↔ 谱面位置（diatonic step 体系）、等音、音分。
///
/// 约定：
/// - MIDI 60 = C4（科学音高记号）
/// - diatonic step = octave * 7 + letterIndex，letterIndex: C=0 D=1 E=2 F=3 G=4 A=5 B=6
/// - 谱面 staff step：0 = 底线（谱表最下方线），
///   每 +1 上移半个线距（线=偶数 step，间=奇数 step）
library;

import 'dart:math' as math;

/// 谱号
enum Clef { treble, bass }

/// 音名字母
const List<String> kNoteLetters = ['C', 'D', 'E', 'F', 'G', 'A', 'B'];

/// 唱名（do re mi fa sol la si）
const List<String> kSolfege = ['Do', 'Re', 'Mi', 'Fa', 'Sol', 'La', 'Si'];

/// 字母对应的自然音半音数（C=0 … B=11）
const List<int> kLetterSemitones = [0, 2, 4, 5, 7, 9, 11];

/// 音符：字母 + 变音记号 + 八度，唯一确定一个 MIDI 音高。
class NoteInfo {
  final int letter; // 0..6
  final int alter; // -1 降号, 0 还原, +1 升号
  final int octave;

  const NoteInfo(this.letter, this.octave, {this.alter = 0});

  int get diatonic => octave * 7 + letter;

  int get midi => (octave + 1) * 12 + kLetterSemitones[letter] + alter;

  /// 如 "C4" "F#5" "Bb3"
  String get name {
    final acc = alter == 1 ? '#' : (alter == -1 ? 'b' : '');
    return '${kNoteLetters[letter]}$acc$octave';
  }

  /// 中文名，如 "升F5" "降B3"
  String get chineseName {
    final acc = alter == 1 ? '升' : (alter == -1 ? '降' : '');
    return '$acc${kNoteLetters[letter]}$octave';
  }

  /// 唱名（忽略变音记号，按字母）
  String get solfege => kSolfege[letter];

  @override
  bool operator ==(Object other) =>
      other is NoteInfo &&
      other.letter == letter &&
      other.alter == alter &&
      other.octave == octave;

  @override
  int get hashCode => Object.hash(letter, alter, octave);

  @override
  String toString() => name;
}

/// 各谱号底线（staff step 0）对应的 diatonic step。
/// 高音谱号底线 = E4（diatonic 4*7+2=30）；低音谱号底线 = G2（2*7+4=18）。
const int kTrebleBottomDiatonic = 30; // E4
const int kBassBottomDiatonic = 18; // G2

/// 频率换算：A4=440Hz。
double midiToFrequency(int midi) => 440.0 * math.pow(2, (midi - 69) / 12);

/// 距最近 MIDI 音的音分数（负=偏低）。
double centsFromNearestMidi(double freq) {
  if (freq <= 0) return 0;
  final double midiFloat = 69 + 12 * (math.log(freq / 440) / math.ln2);
  final int nearest = midiFloat.round();
  return 1200 * (math.log(freq / midiToFrequency(nearest)) / math.ln2);
}

/// 频率 → 最近 MIDI 编号。
int frequencyToNearestMidi(double freq) {
  if (freq <= 0) return -1;
  return (69 + 12 * (math.log(freq / 440) / math.ln2)).round();
}

/// 两个频率间的音分差。
double centsBetween(double f1, double f2) {
  if (f1 <= 0 || f2 <= 0) return 0;
  return 1200 * (math.log(f1 / f2) / math.ln2);
}

/// MIDI → 音名。pc=1,3,6,8,10 时按 [preferSharp] 决定拼写。
NoteInfo midiToNote(int midi, {bool preferSharp = true}) {
  final int octave = midi ~/ 12 - 1;
  final int pc = midi % 12;
  const sharpMap = [
    [0, 0], [0, 1], [1, 0], [1, 1], [2, 0], [3, 0],
    [3, 1], [4, 0], [4, 1], [5, 0], [5, 1], [6, 0],
  ];
  const flatMap = [
    [0, 0], [1, -1], [1, 0], [2, -1], [2, 0], [3, 0],
    [4, -1], [4, 0], [5, -1], [5, 0], [6, -1], [6, 0],
  ];
  final entry = (preferSharp ? sharpMap : flatMap)[pc];
  return NoteInfo(entry[0], octave, alter: entry[1]);
}

/// MIDI → 采样文件名（黑键一律用降号命名：Db/Eb/Gb/Ab/Bb）。
String midiToSampleAsset(int midi) {
  final int octave = midi ~/ 12 - 1;
  final int pc = midi % 12;
  const flatNames = ['C', 'Db', 'D', 'Eb', 'E', 'F', 'Gb', 'G', 'Ab', 'A', 'Bb', 'B'];
  return 'samples/${flatNames[pc]}$octave.mp3';
}

/// 音符在指定谱号下的 staff step（0=底线，负=下方）。
int staffStepOfDiatonic(int diatonic, Clef clef) {
  final int ref = clef == Clef.treble ? kTrebleBottomDiatonic : kBassBottomDiatonic;
  return diatonic - ref;
}

/// 音符在指定谱号下是否「舒适」（加线不超过 1 条）。
bool isComfortableOnClef(int diatonic, Clef clef) {
  final int step = staffStepOfDiatonic(diatonic, clef);
  return step >= -2 && step <= 10;
}

/// 为音符选择更合适的谱号（大谱表用）。
Clef bestClefForDiatonic(int diatonic) =>
    diatonic >= kTrebleBottomDiatonic - 4 ? Clef.treble : Clef.bass;
// 中央 C4 (diatonic 28) 及以上走高音谱；B3 以下走低音谱。

/// 一个音符在指定谱号下需要的加线 staff step 列表（谱表边到音符之间）。
List<int> ledgerLineSteps(int staffStep) {
  final List<int> lines = [];
  if (staffStep > 8) {
    for (int s = 10; s <= staffStep - (staffStep.isEven ? 0 : 1); s += 2) {
      lines.add(s);
    }
  } else if (staffStep < 0) {
    for (int s = -2; s >= staffStep + (staffStep.isEven ? 0 : 1); s -= 2) {
      lines.add(s);
    }
  }
  return lines;
}

/// 等音判断（同 MIDI 即等音）。
bool isEnharmonic(int midiA, int midiB) => midiA == midiB;

/// 常用音域
const int kMidiMin = 21; // A0
const int kMidiMax = 108; // C8

/// 88 键中白键判定
bool isWhiteKey(int midi) => [0, 2, 4, 5, 7, 9, 11].contains(midi % 12);

/// 键盘上白键的「白键序号」（从 A0=0 开始计），用于布局。
int whiteKeyIndex(int midi) {
  // A0 是第 0 个白键；A..B 每 octave 7 个白键
  int count = 0;
  for (int m = kMidiMin; m < midi; m++) {
    if (isWhiteKey(m)) count++;
  }
  return count;
}

/// 键盘白键总数（52）
int get totalWhiteKeys {
  int count = 0;
  for (int m = kMidiMin; m <= kMidiMax; m++) {
    if (isWhiteKey(m)) count++;
  }
  return count;
}

/// 黑键所属白键的左右偏移描述：返回 (左侧白键 midi, 右侧白键 midi)
(int, int)? blackKeyNeighbors(int midi) {
  switch (midi % 12) {
    case 1:
      return (midi - 1, midi + 1); // C#
    case 3:
      return (midi - 1, midi + 1); // D#
    case 6:
      return (midi - 1, midi + 1); // F#
    case 8:
      return (midi - 1, midi + 1); // G#
    case 10:
      return (midi - 1, midi + 1); // A#
  }
  return null;
}
