import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../audio/piano_synth.dart';
import '../render/staff_painter.dart';
import '../state/stats_store.dart';
import '../theory/music_theory.dart';
import '../widgets/staff_view.dart';
import '../theory/staff_layout.dart';

enum SightMode { a, b }

enum ClefRange { treble, bass, grand }

/// 一道识谱题
class SightQuestion {
  final int midi;
  final NoteInfo info;
  final Clef clef;

  /// 模式 B 的四个候选位置（diatonic step 表示），含正确答案
  final List<int>? candidatesB;
  final int? correctBIndex;

  const SightQuestion({
    required this.midi,
    required this.info,
    required this.clef,
    this.candidatesB,
    this.correctBIndex,
  });
}

class SightreadPage extends StatefulWidget {
  const SightreadPage({super.key});

  @override
  State<SightreadPage> createState() => _SightreadPageState();
}

class _SightreadPageState extends State<SightreadPage> {
  final math.Random _rnd = math.Random();
  SightMode _mode = SightMode.a;
  ClefRange _range = ClefRange.grand;
  bool _withAccidentals = true;

  static const int kQuestionsPerRound = 10;

  late SightQuestion _question;
  int _qIndex = 0;
  int _correct = 0;
  int _combo = 0;
  int _bestCombo = 0;
  int _wrongAnswers = 0;
  DateTime? _roundStart;
  bool _roundOver = false;

  String? _feedback; // 答对/答错提示
  bool _lastCorrect = false;
  int? _selectedAlter; // 模式 A 选中的变音记号
  int _selectedLetter = -1;

  @override
  void initState() {
    super.initState();
    _nextQuestion();
  }

  void _nextQuestion() {
    setState(() {
      _question = _generateQuestion();
      _feedback = null;
      _selectedAlter = null;
      _selectedLetter = -1;
      _qIndex++;
      if (_qIndex == 1) _roundStart = DateTime.now();
    });
  }

  SightQuestion _generateQuestion() {
    // 谱号
    Clef clef;
    switch (_range) {
      case ClefRange.treble:
        clef = Clef.treble;
      case ClefRange.bass:
        clef = Clef.bass;
      case ClefRange.grand:
        clef = _rnd.nextBool() ? Clef.treble : Clef.bass;
    }

    // 舒适区 diatonic：staff step -2..10
    final int ref = clef == Clef.treble ? kTrebleBottomDiatonic : kBassBottomDiatonic;
    final int diatonic = ref - 2 + _rnd.nextInt(13); // -2..10

    // 变音记号（模式 A 且开关打开时 50% 概率）
    int alter = 0;
    if (_mode == SightMode.a && _withAccidentals && _rnd.nextBool()) {
      alter = _rnd.nextBool() ? 1 : -1;
      // 升号不在 B/E 上，降号不在 C/F 上（避免双重变音）
      final int letter = diatonic % 7;
      if (alter == 1 && (letter == 2 || letter == 6)) alter = 0;
      if (alter == -1 && (letter == 0 || letter == 3)) alter = 0;
    }

    final int letter = diatonic % 7;
    final int octave = diatonic ~/ 7;
    final NoteInfo info = NoteInfo(letter, octave, alter: alter);
    final int midi = info.midi;

    if (_mode == SightMode.b) {
      // 模式 B：四个谱面位置候选（音符还原记号拼写，不考变音）
      final int naturalDiatonic = diatonic ~/ 7 * 7 + letter;
      final Set<int> options = {naturalDiatonic};
      while (options.length < 4) {
        final int d = ref - 2 + _rnd.nextInt(13);
        options.add(d);
      }
      final List<int> shuffled = options.toList()..shuffle(_rnd);
      return SightQuestion(
        midi: midi,
        info: NoteInfo(letter, octave),
        clef: clef,
        candidatesB: shuffled,
        correctBIndex: shuffled.indexOf(naturalDiatonic),
      );
    }
    return SightQuestion(midi: midi, info: info, clef: clef);
  }

  void _answerModeA(int letter, int alter) {
    if (_feedback != null) return; // 已作答
    final NoteInfo expect = _question.info;
    final bool correct = letter == expect.letter && alter == expect.alter;
    _applyResult(correct);
    setState(() {
      _selectedLetter = letter;
      _selectedAlter = alter;
      _feedback = correct
          ? '答对了！${expect.chineseName}'
          : '正确答案：${expect.chineseName}（${expect.solfege}）';
      _lastCorrect = correct;
    });
    // 播放该音，帮助建立音-谱联系
    gPianoSynth.playMidi(_question.midi);
  }

  void _answerModeB(int tapIndex) {
    if (_feedback != null) return;
    final bool correct = tapIndex == _question.correctBIndex;
    _applyResult(correct);
    setState(() {
      _feedback = correct
          ? '正确！${_question.info.name}'
          : '正确的是第 ${(_question.correctBIndex! + 1)} 个位置（${_question.info.name}）';
      _lastCorrect = correct;
    });
    gPianoSynth.playMidi(_question.midi);
  }

  void _applyResult(bool correct) {
    if (correct) {
      _correct++;
      _combo++;
      _bestCombo = math.max(_bestCombo, _combo);
    } else {
      _combo = 0;
      _wrongAnswers++;
    }
    if (_qIndex >= kQuestionsPerRound) {
      _roundOver = true;
    }
  }

  Future<void> _finishRound() async {
    final duration = DateTime.now().difference(_roundStart ?? DateTime.now());
    await StatsStore().add(StatsRecord(
      date: DateTime.now(),
      mode: '识谱练习',
      detail: _mode == SightMode.a ? '看谱答音名' : '看音名找谱位',
      accuracy: _correct / kQuestionsPerRound,
      durationMs: duration.inMilliseconds,
    ));
    if (!mounted) return;
    final accuracy = (_correct / kQuestionsPerRound * 100).toStringAsFixed(0);
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Text('本轮结束'),
        content: Text('正确 $_correct/$kQuestionsPerRound（$accuracy%）\n'
            '错题 $_wrongAnswers 道 · 最长连击 $_bestCombo\n'
            '用时 ${duration.inSeconds} 秒'),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
              Navigator.of(context).pop();
            },
            child: const Text('返回'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.of(context).pop();
              setState(() {
                _qIndex = 0;
                _correct = 0;
                _combo = 0;
                _bestCombo = 0;
                _wrongAnswers = 0;
                _roundStart = DateTime.now();
                _roundOver = false;
                _feedback = null;
                _nextQuestion();
              });
            },
            child: const Text('再来一轮'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('识谱练习'), centerTitle: true),
      body: Column(
        children: [
          // 设置行
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Row(
              children: [
                SegmentedButton<SightMode>(
                  segments: const [
                    ButtonSegment(value: SightMode.a, label: Text('看谱答音名')),
                    ButtonSegment(value: SightMode.b, label: Text('找谱位')),
                  ],
                  selected: {_mode},
                  onSelectionChanged: (s) {
                    setState(() {
                      _mode = s.first;
                      _nextQuestion();
                    });
                  },
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                const Text('范围'),
                const SizedBox(width: 8),
                Expanded(
                  child: SegmentedButton<ClefRange>(
                    segments: const [
                      ButtonSegment(value: ClefRange.treble, label: Text('高音谱')),
                      ButtonSegment(value: ClefRange.bass, label: Text('低音谱')),
                      ButtonSegment(value: ClefRange.grand, label: Text('大谱表')),
                    ],
                    selected: {_range},
                    showSelectedIcon: false,
                    onSelectionChanged: (s) {
                      setState(() {
                        _range = s.first;
                        _nextQuestion();
                      });
                    },
                  ),
                ),
              ],
            ),
          ),
          if (_mode == SightMode.a)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: Row(
                children: [
                  const Text('升降号'),
                  Switch(
                    value: _withAccidentals,
                    onChanged: (v) => setState(() {
                      _withAccidentals = v;
                      _nextQuestion();
                    }),
                  ),
                  const Spacer(),
                  Text('$_qIndex/$kQuestionsPerRound 题 · 对 $_correct · 连击 $_combo',
                      style: theme.textTheme.bodySmall),
                ],
              ),
            ),
          const SizedBox(height: 4),
          // 谱面
          Expanded(
            child: _roundOver ? _buildRoundOver() : _buildQuestionArea(),
          ),
        ],
      ),
    );
  }

  String get _progressLabel =>
      '$_qIndex/$kQuestionsPerRound · 对 $_correct · 连击 $_combo';

  Widget _buildRoundOver() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text('本轮完成！正确率 ${(_correct / kQuestionsPerRound * 100).toStringAsFixed(0)}%',
              style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 16),
          FilledButton(onPressed: _finishRound, child: const Text('查看成绩并保存')),
        ],
      ),
    );
  }

  Widget _buildQuestionArea() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(_progressLabel,
                  style: Theme.of(context).textTheme.bodySmall),
              if (_feedback != null)
                Expanded(
                  child: Text(
                    _feedback!,
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      color: _lastCorrect ? Colors.green.shade700 : Colors.red.shade600,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Stack(
              children: [
                _buildStaff(),
                if (_mode == SightMode.b)
                  GestureDetector(
                    onTapUp: (details) => _handleStaffTap(details.localPosition),
                    behavior: HitTestBehavior.translucent,
                  ),
              ],
            ),
          ),
        ),
        _buildAnswerArea(),
        const SizedBox(height: 12),
      ],
    );
  }

  Widget _buildStaff() {
    final double width = MediaQuery.of(context).size.width;
    if (_mode == SightMode.a) {
      return StaffView(
        clefs: [_question.clef],
        notes: [
          StaffNoteRender(
            midi: _question.midi,
            x: width / 2 + 20,
            state: NoteState.current,
            preferSharp: true,
            beats: 1,
          ),
        ],
        timeSig: null,
        height: 240,
      );
    } else {
      // 模式 B：四个候选位置
      final List<RenderNote> renderNotes = [];
      for (int i = 0; i < _question.candidatesB!.length; i++) {
        final int d = _question.candidatesB![i];
        final int letter = d % 7;
        final int octave = d ~/ 7;
        final NoteState state =
            i == _question.correctBIndex && _feedback != null
                ? NoteState.answer
                : NoteState.pending;
        renderNotes.add(
            RenderNote(NoteInfo(letter, octave).midi, state: state, beats: 1));
      }
      return StaffView(
        clefs: [_question.clef],
        notes: StaffView.spreadNotes(renderNotes, width, startX: 120),
        height: 240,
      );
    }
  }

  void _handleStaffTap(Offset local) {
    // 用与 painter 相同的几何计算各候选音符的命中矩形
    const double height = 240;
    const double units = 11.0; // 单谱表
    final double ls = height / units;
    final GrandStaffLayout layout =
        GrandStaffLayout.standard(lineSpacing: ls, trebleTop: ls * 2.5);
    final double width = MediaQuery.of(context).size.width;
    const double startX = 120;
    final double usable = width - startX - 20;
    final double gap = _question.candidatesB!.length > 1
        ? usable / (_question.candidatesB!.length - 1)
        : 0;
    for (int i = 0; i < _question.candidatesB!.length; i++) {
      final double x = startX + gap * i;
      final int d = _question.candidatesB![i];
      final int step = staffStepOfDiatonic(d, _question.clef);
      final StaffGeometry g =
          _question.clef == Clef.treble ? layout.treble : layout.bass;
      final double y = g.yOfStep(step);
      final Rect hit = Rect.fromCenter(
          center: Offset(x, y), width: 56, height: ls * 1.6);
      if (hit.contains(local)) {
        _answerModeB(i);
        return;
      }
    }
  }

  Widget _buildAnswerArea() {
    if (_mode == SightMode.a) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Column(
          children: [
            Row(
              children: [
                for (final letter in ['C', 'D', 'E', 'F', 'G', 'A', 'B'])
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          backgroundColor: _selectedLetter == _letterIndex(letter)
                              ? _lastCorrect
                                  ? Colors.green.shade100
                                  : Colors.red.shade100
                              : null,
                        ),
                        onPressed: () => _answerModeA(_letterIndex(letter), _selectedAlter ?? 0),
                        child: Text(letter, style: const TextStyle(fontSize: 16)),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                for (final entry in [
                  ['♮ 还原', 0],
                  ['# 升', 1],
                  ['b 降', -1],
                ])
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          backgroundColor: _selectedAlter == entry[1]
                              ? Theme.of(context).colorScheme.primaryContainer
                              : null,
                        ),
                        onPressed: () {
                          setState(() => _selectedAlter = entry[1] as int);
                          if (_selectedLetter >= 0) {
                            _answerModeA(_selectedLetter, entry[1] as int);
                          }
                        },
                        child: Text(entry[0] as String),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      );
    } else {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 40),
        child: Text(
          _feedback == null ? '在谱上点击 ${_question.info.name} 的位置' : _feedback!,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      );
    }
  }

  int _letterIndex(String letter) => kNoteLetters.indexOf(letter);

  @override
  void dispose() {
    super.dispose();
  }
}
