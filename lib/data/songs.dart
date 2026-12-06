/// 内置曲目：单手入门，难度 ★1-3。
/// 音符三元组 (midi, 拍数, 歌词?)，按小节组织。
library;

class SongNote {
  final int midi;
  final double beats;
  final String? lyric;

  const SongNote(this.midi, this.beats, [this.lyric]);
}

class Song {
  final String title;
  final String key; // 调号描述，如 "C大调"
  final String timeSig; // 拍号，如 "4/4"
  final int difficulty; // 1-3
  final bool preferSharp; // 升号拼写（致爱丽丝/月光）
  final List<List<SongNote>> measures;

  const Song({
    required this.title,
    required this.key,
    required this.timeSig,
    required this.difficulty,
    required this.measures,
    this.preferSharp = false,
  });

  int get noteCount => measures.fold(0, (sum, m) => sum + m.length);

  List<SongNote> get allNotes => measures.expand((m) => m).toList();
}

// —— 音高速查：C4=60 D4=62 E4=64 F4=65 G4=67 A4=69 B4=71
// C5=72 D5=74 E5=76 F5=77 G5=79 A5=81；G3=55 C3=48 D3=50 E3=52 F3=53 A3=57 B3=59
// 黑键：C#4=61 D#4=63 F#4=66 G#4=68 D#5=75 C#4=61 D5=74

const List<Song> kSongs = [
  Song(
    title: '小星星',
    key: 'C大调',
    timeSig: '4/4',
    difficulty: 1,
    measures: [
      [SongNote(60, 1, '一'), SongNote(60, 1, '闪'), SongNote(67, 1, '一'), SongNote(67, 1, '闪')],
      [SongNote(69, 1, '亮'), SongNote(69, 1, '晶'), SongNote(67, 2, '晶')],
      [SongNote(65, 1, '满'), SongNote(65, 1, '天'), SongNote(64, 1, '都'), SongNote(64, 1, '是')],
      [SongNote(62, 1, '小'), SongNote(62, 1, '星'), SongNote(60, 2, '星')],
      [SongNote(67, 1, '挂'), SongNote(67, 1, '在'), SongNote(65, 1, '天'), SongNote(65, 1, '上')],
      [SongNote(64, 1, '放'), SongNote(64, 1, '光'), SongNote(62, 2, '明')],
      [SongNote(67, 1, '好'), SongNote(67, 1, '像'), SongNote(65, 1, '许'), SongNote(65, 1, '多')],
      [SongNote(64, 1, '小'), SongNote(64, 1, '眼'), SongNote(62, 2, '睛')],
      [SongNote(60, 1, '一'), SongNote(60, 1, '闪'), SongNote(67, 1, '一'), SongNote(67, 1, '闪')],
      [SongNote(69, 1, '亮'), SongNote(69, 1, '晶'), SongNote(67, 2, '晶')],
      [SongNote(65, 1, '满'), SongNote(65, 1, '天'), SongNote(64, 1, '都'), SongNote(64, 1, '是')],
      [SongNote(62, 1, '小'), SongNote(62, 1, '星'), SongNote(60, 2, '星')],
    ],
  ),
  Song(
    title: '两只老虎',
    key: 'C大调',
    timeSig: '4/4',
    difficulty: 1,
    measures: [
      [SongNote(60, 1, '两'), SongNote(62, 1, '只'), SongNote(64, 1, '老'), SongNote(60, 1, '虎')],
      [SongNote(60, 1, '两'), SongNote(62, 1, '只'), SongNote(64, 1, '老'), SongNote(60, 1, '虎')],
      [SongNote(64, 1, '跑'), SongNote(65, 1, '得'), SongNote(67, 2, '快')],
      [SongNote(64, 1, '跑'), SongNote(65, 1, '得'), SongNote(67, 2, '快')],
      [SongNote(67, 0.5, '一'), SongNote(69, 0.5, '只'), SongNote(67, 0.5, '没'), SongNote(65, 0.5, '有'), SongNote(64, 1, '耳'), SongNote(60, 1, '朵')],
      [SongNote(67, 0.5, '一'), SongNote(69, 0.5, '只'), SongNote(67, 0.5, '没'), SongNote(65, 0.5, '有'), SongNote(64, 1, '眼'), SongNote(60, 1, '睛')],
      [SongNote(60, 1, '真'), SongNote(55, 1, '奇'), SongNote(60, 2, '怪')],
      [SongNote(60, 1, '真'), SongNote(55, 1, '奇'), SongNote(60, 2, '怪')],
    ],
  ),
  Song(
    title: '欢乐颂',
    key: 'C大调',
    timeSig: '4/4',
    difficulty: 1,
    measures: [
      [SongNote(64, 1), SongNote(64, 1), SongNote(65, 1), SongNote(67, 1)],
      [SongNote(67, 1), SongNote(65, 1), SongNote(64, 1), SongNote(62, 1)],
      [SongNote(60, 1), SongNote(60, 1), SongNote(62, 1), SongNote(64, 1)],
      [SongNote(64, 1.5), SongNote(62, 0.5), SongNote(62, 2)],
      [SongNote(64, 1), SongNote(64, 1), SongNote(65, 1), SongNote(67, 1)],
      [SongNote(67, 1), SongNote(65, 1), SongNote(64, 1), SongNote(62, 1)],
      [SongNote(60, 1), SongNote(60, 1), SongNote(62, 1), SongNote(64, 1)],
      [SongNote(62, 1.5), SongNote(60, 0.5), SongNote(60, 2)],
    ],
  ),
  Song(
    title: '生日快乐',
    key: 'C大调',
    timeSig: '3/4',
    difficulty: 2,
    measures: [
      [SongNote(67, 0.5, '祝'), SongNote(67, 0.5, '你')],
      [SongNote(69, 1, '生'), SongNote(67, 1, '日'), SongNote(72, 1, '快')],
      [SongNote(71, 3, '乐')],
      [SongNote(67, 0.5, '祝'), SongNote(67, 0.5, '你')],
      [SongNote(69, 1, '生'), SongNote(67, 1, '日'), SongNote(74, 1, '快')],
      [SongNote(72, 3, '乐')],
      [SongNote(67, 0.5, '祝'), SongNote(67, 0.5, '你')],
      [SongNote(79, 1, '生'), SongNote(76, 1, '日'), SongNote(72, 1, '快')],
      [SongNote(71, 1, '乐'), SongNote(69, 2, '亲')],
      [SongNote(77, 0.5, '祝'), SongNote(77, 0.5, '你')],
      [SongNote(76, 1, '生'), SongNote(72, 1, '日'), SongNote(74, 1, '快')],
      [SongNote(72, 3, '乐')],
    ],
  ),
  Song(
    title: '茉莉花',
    key: 'C大调',
    timeSig: '4/4',
    difficulty: 2,
    measures: [
      [SongNote(64, 1, '好'), SongNote(64, 1, '一'), SongNote(67, 1, '朵'), SongNote(69, 1, '美')],
      [SongNote(72, 1, '丽'), SongNote(72, 1, '的'), SongNote(69, 2, '花')],
      [SongNote(64, 1, '好'), SongNote(64, 1, '一'), SongNote(67, 1, '朵'), SongNote(69, 1, '美')],
      [SongNote(72, 1, '丽'), SongNote(72, 1, '的'), SongNote(69, 2, '花')],
      [SongNote(72, 1, '芬'), SongNote(72, 1, '芳'), SongNote(69, 1, '美'), SongNote(67, 1, '丽')],
      [SongNote(69, 1, '满'), SongNote(69, 1, '枝'), SongNote(67, 2, '桠')],
      [SongNote(64, 1, '又'), SongNote(64, 1, '香'), SongNote(67, 1, '又'), SongNote(67, 1, '白')],
      [SongNote(69, 1, '人'), SongNote(67, 1, '人'), SongNote(64, 2, '夸')],
      [SongNote(64, 1, '让'), SongNote(64, 1, '我'), SongNote(67, 1, '来'), SongNote(69, 1, '摘')],
      [SongNote(72, 1, '下'), SongNote(69, 2, '送'), SongNote(64, 1, '给')],
      [SongNote(64, 1, '好'), SongNote(64, 1, '一'), SongNote(67, 1, '朵'), SongNote(69, 1, '美')],
      [SongNote(72, 1, '丽'), SongNote(72, 1, '的'), SongNote(69, 2, '花')],
    ],
  ),
  Song(
    title: '铃儿响叮当',
    key: 'G大调',
    timeSig: '4/4',
    difficulty: 2,
    preferSharp: true,
    measures: [
      [SongNote(66, 1, '铃'), SongNote(66, 1, '儿'), SongNote(66, 2, '响')],
      [SongNote(66, 1, '铃'), SongNote(66, 1, '儿'), SongNote(66, 2, '响')],
      [SongNote(66, 1, '铃'), SongNote(69, 1, '儿'), SongNote(62, 1.5, '响'), SongNote(64, 0.5, '叮')],
      [SongNote(67, 1, '当'), SongNote(67, 1, '我'), SongNote(67, 1, '们'), SongNote(67, 1, '在')],
      [SongNote(67, 1, '雪'), SongNote(67, 1, '橇'), SongNote(66, 1, '上'), SongNote(66, 1, '滑')],
      [SongNote(66, 1, '过'), SongNote(66, 1, '雪'), SongNote(69, 1, '原'), SongNote(69, 1, '呀')],
      [SongNote(67, 1, '马'), SongNote(67, 1, '儿'), SongNote(64, 1, '跑'), SongNote(64, 1, '得')],
      [SongNote(62, 4, '快')],
      [SongNote(66, 1, '铃'), SongNote(66, 1, '儿'), SongNote(66, 2, '响')],
      [SongNote(66, 1, '铃'), SongNote(66, 1, '儿'), SongNote(66, 2, '响')],
      [SongNote(66, 1, '铃'), SongNote(69, 1, '儿'), SongNote(62, 1.5, '响'), SongNote(64, 0.5, '叮')],
      [SongNote(67, 1, '当'), SongNote(67, 1, '我'), SongNote(67, 1, '们'), SongNote(67, 1, '在')],
      [SongNote(67, 1, '雪'), SongNote(67, 1, '橇'), SongNote(66, 1, '上'), SongNote(66, 1, '滑')],
      [SongNote(66, 1, '过'), SongNote(66, 1, '雪'), SongNote(69, 1, '原'), SongNote(69, 1, '呀')],
      [SongNote(67, 1, '马'), SongNote(67, 1, '儿'), SongNote(64, 1, '跑'), SongNote(64, 1, '得')],
      [SongNote(62, 4, '快')],
    ],
  ),
  Song(
    title: '致爱丽丝（主题）',
    key: 'a小调',
    timeSig: '3/8',
    difficulty: 2,
    preferSharp: true,
    measures: [
      [SongNote(76, 0.5), SongNote(75, 0.5)], // 弱起
      [SongNote(76, 0.5), SongNote(75, 0.5), SongNote(76, 0.5)],
      [SongNote(71, 0.5), SongNote(74, 0.5), SongNote(72, 0.5)],
      [SongNote(69, 1.0), SongNote(60, 0.25), SongNote(64, 0.25)],
      [SongNote(69, 0.5), SongNote(71, 1.0)],
      [SongNote(64, 0.25), SongNote(68, 0.25), SongNote(71, 1.0)],
      [SongNote(72, 1.0), SongNote(64, 0.5)],
      [SongNote(76, 0.5), SongNote(75, 0.5)], // 反复弱起
      [SongNote(76, 0.5), SongNote(75, 0.5), SongNote(76, 0.5)],
      [SongNote(71, 0.5), SongNote(74, 0.5), SongNote(72, 0.5)],
      [SongNote(69, 1.0), SongNote(60, 0.25), SongNote(64, 0.25)],
      [SongNote(69, 0.5), SongNote(71, 1.0)],
      [SongNote(64, 0.25), SongNote(72, 0.25), SongNote(71, 1.0)],
      [SongNote(69, 1.5)],
    ],
  ),
  Song(
    title: '月光奏鸣曲（首句）',
    key: '#c小调',
    timeSig: '4/4',
    difficulty: 3,
    preferSharp: true,
    measures: [
      [SongNote(56, 1 / 3), SongNote(61, 1 / 3), SongNote(64, 1 / 3), SongNote(56, 1 / 3), SongNote(61, 1 / 3), SongNote(64, 1 / 3), SongNote(56, 1 / 3), SongNote(61, 1 / 3), SongNote(64, 1 / 3), SongNote(56, 1 / 3), SongNote(61, 1 / 3), SongNote(64, 1 / 3)],
      [SongNote(56, 1 / 3), SongNote(61, 1 / 3), SongNote(64, 1 / 3), SongNote(56, 1 / 3), SongNote(61, 1 / 3), SongNote(64, 1 / 3), SongNote(56, 1 / 3), SongNote(61, 1 / 3), SongNote(64, 1 / 3), SongNote(56, 1 / 3), SongNote(61, 1 / 3), SongNote(64, 1 / 3)],
      [SongNote(57, 1 / 3), SongNote(61, 1 / 3), SongNote(64, 1 / 3), SongNote(57, 1 / 3), SongNote(61, 1 / 3), SongNote(64, 1 / 3), SongNote(57, 1 / 3), SongNote(62, 1 / 3), SongNote(66, 1 / 3), SongNote(57, 1 / 3), SongNote(62, 1 / 3), SongNote(66, 1 / 3)],
      [SongNote(56, 1 / 3), SongNote(61, 1 / 3), SongNote(64, 1 / 3), SongNote(56, 1 / 3), SongNote(61, 1 / 3), SongNote(64, 1 / 3), SongNote(56, 1 / 3), SongNote(61, 1 / 3), SongNote(63, 1 / 3), SongNote(56, 1 / 3), SongNote(61, 1 / 3), SongNote(63, 1 / 3)],
      [SongNote(68, 4, '旋律入')],
    ],
  ),
];
