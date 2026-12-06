/// 可滚动屏幕键盘组件：命中测试与绘制共用 KeyboardPainter 几何。
library;

import 'package:flutter/material.dart';

import '../render/keyboard_painter.dart';

class KeyboardView extends StatefulWidget {
  final int minMidi;
  final int maxMidi;
  final double height;

  /// 高亮（expected/correct/wrong 由父级传入）
  final Map<int, Set<KeyHighlight>> highlights;

  /// 按键回调（触屏弹奏）
  final void Function(int midi)? onKeyPress;

  /// 键盘点击回调（听音训练答题区分）
  final ScrollController? controller;

  const KeyboardView({
    super.key,
    this.minMidi = 21,
    this.maxMidi = 108,
    this.height = 170,
    this.highlights = const {},
    this.onKeyPress,
    this.controller,
  });

  @override
  State<KeyboardView> createState() => _KeyboardViewState();
}

class _KeyboardViewState extends State<KeyboardView> {
  final Map<int, Set<KeyHighlight>> _pressed = {};
  final Map<int, int?> _pointerMidi = {};

  Map<int, Set<KeyHighlight>> get _merged {
    final Map<int, Set<KeyHighlight>> out = {};
    for (final e in widget.highlights.entries) {
      out[e.key] = {...e.value};
    }
    for (final e in _pressed.entries) {
      out.putIfAbsent(e.key, () => {}).add(KeyHighlight.pressed);
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final ScrollController scroll = widget.controller ?? ScrollController();
    return SizedBox(
      height: widget.height,
      child: Listener(
        onPointerDown: (event) => _handle(event, scroll, down: true),
        onPointerMove: (event) => _handle(event, scroll, down: true, moving: true),
        onPointerUp: (event) => _handle(event, scroll, down: false),
        onPointerCancel: (event) => _handle(event, scroll, down: false),
        child: SingleChildScrollView(
          controller: scroll,
          scrollDirection: Axis.horizontal,
          child: SizedBox(
            width: _totalWidth,
            child: CustomPaint(
              size: Size(_totalWidth, widget.height),
              painter: KeyboardPainter(
                minMidi: widget.minMidi,
                maxMidi: widget.maxMidi,
                highlights: _merged,
              ),
            ),
          ),
        ),
      ),
    );
  }

  double get _totalWidth {
    int whiteCount = 0;
    for (int m = widget.minMidi; m <= widget.maxMidi; m++) {
      if (m % 12 == 0 || m % 12 == 2 || m % 12 == 4 || m % 12 == 5 ||
          m % 12 == 7 || m % 12 == 9 || m % 12 == 11) {
        whiteCount++;
      }
    }
    return whiteCount * KeyboardPainter.whiteKeyWidth;
  }

  void _handle(PointerEvent event, ScrollController scroll,
      {required bool down, bool moving = false}) {
    // 视口坐标 → 内容坐标：global 转局部后再加滚动偏移
    final RenderBox? box = context.findRenderObject() as RenderBox?;
    if (box == null) return;
    final Offset local = box.globalToLocal(event.position);
    final Offset content = Offset(local.dx + scroll.offset, local.dy);
    final int midi = hitTestMidi(content, Size(_totalWidth, widget.height),
        widget.minMidi, widget.maxMidi);
    if (midi < 0) return;
    if (down) {
      if (_pointerMidi[event.pointer] == midi && moving) return;
      _pointerMidi[event.pointer] = midi;
      _pressed[midi] = {KeyHighlight.pressed};
      setState(() {});
      widget.onKeyPress?.call(midi);
    } else {
      _pointerMidi.remove(event.pointer);
      _pressed.remove(midi);
      setState(() {});
    }
  }

  /// 滚动到指定 midi（自动跟随）
  void scrollToMidi(ScrollController scroll, int midi, double viewportWidth) {
    final List<KeySpec> specs = KeyboardPainter(
            minMidi: widget.minMidi, maxMidi: widget.maxMidi)
        .keySpecs(Size(_totalWidth, widget.height));
    for (final KeySpec k in specs) {
      if (k.midi == midi) {
        final double target =
            (k.rect.center.dx - viewportWidth / 2).clamp(0.0, _totalWidth);
        scroll.animateTo(target,
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOut);
        return;
      }
    }
  }
}
