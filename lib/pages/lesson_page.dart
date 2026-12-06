import 'package:flutter/material.dart';

import '../audio/piano_synth.dart';
import '../data/lesson_content.dart';

class LessonPage extends StatefulWidget {
  const LessonPage({super.key});

  @override
  State<LessonPage> createState() => _LessonPageState();
}

class _LessonPageState extends State<LessonPage> {
  final PageController _pageController = PageController();

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('学习中心 · 识谱课程'),
        centerTitle: true,
      ),
      body: PageView.builder(
        controller: _pageController,
        itemCount: kLessons.length,
        itemBuilder: (context, index) {
          return _LessonCard(
            lesson: kLessons[index],
            index: index,
            isLast: index == kLessons.length - 1,
            onNext: () {
              _pageController.nextPage(
                  duration: const Duration(milliseconds: 350),
                  curve: Curves.easeInOut);
            },
          );
        },
      ),
    );
  }
}

class _LessonCard extends StatefulWidget {
  final Lesson lesson;
  final int index;
  final bool isLast;
  final VoidCallback onNext;

  const _LessonCard({
    required this.lesson,
    required this.index,
    required this.isLast,
    required this.onNext,
  });

  @override
  State<_LessonCard> createState() => _LessonCardState();
}

class _LessonCardState extends State<_LessonCard> {
  /// 每题选择：questionIndex → optionIndex
  final Map<int, int> _answers = {};

  bool get _quizDone =>
      _answers.length == widget.lesson.quiz.length &&
      _answers.entries
          .every((e) => e.value == widget.lesson.quiz[e.key].answerIndex);

  int get _correctCount {
    int c = 0;
    _answers.forEach((qi, oi) {
      if (widget.lesson.quiz[qi].answerIndex == oi) c++;
    });
    return c;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final lesson = widget.lesson;
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text('${lesson.code} · ${lesson.title}',
            style: theme.textTheme.headlineSmall
                ?.copyWith(fontWeight: FontWeight.bold)),
        const SizedBox(height: 4),
        Text('第 ${widget.index + 1} / ${kLessons.length} 课 · 左右滑动切换',
            style: theme.textTheme.bodySmall?.copyWith(color: Colors.black38)),
        const SizedBox(height: 16),
        for (int i = 0; i < lesson.sections.length; i++) ...[
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(lesson.sections[i].title,
                      style: theme.textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  Text(lesson.sections[i].body,
                      style: theme.textTheme.bodyMedium
                          ?.copyWith(height: 1.6)),
                  if (lesson.sections[i].demoNotes != null) ...[
                    const SizedBox(height: 10),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        icon: const Icon(Icons.volume_up, size: 18),
                        label: const Text('试听演示音'),
                        onPressed: () {
                          final notes = lesson.sections[i].demoNotes!;
                          for (int j = 0; j < notes.length; j++) {
                            Future.delayed(Duration(milliseconds: 550 * j), () {
                              gPianoSynth.playMidi(notes[j]);
                            });
                          }
                        },
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
        ],
        const Divider(),
        Text('随堂小测（${lesson.quiz.length} 题）',
            style: theme.textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        for (int qi = 0; qi < lesson.quiz.length; qi++)
          _QuizTile(
            quiz: lesson.quiz[qi],
            selected: _answers[qi],
            onSelect: (oi) => setState(() => _answers[qi] = oi),
          ),
        const SizedBox(height: 12),
        if (_answers.length == lesson.quiz.length)
          Text(
            _quizDone
                ? '🎉 全部答对！可以进入下一课了。'
                : '答对 $_correctCount/${lesson.quiz.length}，红字为正确答案，再看看上面的内容吧。',
            style: TextStyle(
              color: _quizDone ? Colors.green.shade700 : Colors.orange.shade800,
              fontWeight: FontWeight.bold,
            ),
          ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                icon: const Icon(Icons.arrow_forward),
                label: Text(widget.isLast ? '完成课程' : '下一课'),
                onPressed: _quizDone
                    ? (widget.isLast
                        ? () => Navigator.of(context).pop()
                        : widget.onNext)
                    : null,
              ),
            ),
          ],
        ),
        const SizedBox(height: 30),
      ],
    );
  }
}

class _QuizTile extends StatelessWidget {
  final LessonQuiz quiz;
  final int? selected;
  final void Function(int) onSelect;

  const _QuizTile({required this.quiz, this.selected, required this.onSelect});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(quiz.question, style: Theme.of(context).textTheme.bodyLarge),
            const SizedBox(height: 8),
            RadioGroup<int>(
              groupValue: selected,
              onChanged: (int? v) {
                if (v != null) onSelect(v);
              },
              child: Column(
                children: [
                  for (int oi = 0; oi < quiz.options.length; oi++)
                    RadioListTile<int>(
                      dense: true,
                      title: Text(
                        quiz.options[oi],
                        style: TextStyle(
                          color: selected == null
                              ? null
                              : (oi == quiz.answerIndex
                                  ? Colors.green.shade700
                                  : (oi == selected
                                      ? Colors.red.shade400
                                      : Colors.black38)),
                          fontWeight: oi == quiz.answerIndex && selected != null
                              ? FontWeight.bold
                              : null,
                        ),
                      ),
                      value: oi,
                      controlAffinity: ListTileControlAffinity.trailing,
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
