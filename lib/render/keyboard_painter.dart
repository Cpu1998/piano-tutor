/// 屏幕键盘渲染：CustomPainter 自绘（A0–C8 全键盘，白键宽 60 逻辑像素标准）。
/// 黑键偏移、按下高亮、C 音标注。
library;

import 'package:flutter/material.dart';

import '../theory/music_theory.dart';

class KeySpec {
  final int midi;
  final bool isBlack;
  final Rect rect;

  const KeySpec(this.midi, this.isBlack, this.rect);
}

/// 键盘状态色
class KeyHighlight {
  /// pressed: 用户按下；expected: 期望键（跟弹）；correct/wrong: 反馈闪烁
  final String kind;
  const KeyHighlight._(this.kind);
  static const KeyHighlight pressed = KeyHighlight._('pressed');
  static const KeyHighlight expected = KeyHighlight._('expected');
  static const KeyHighlight correct = KeyHighlight._('correct');
  static const KeyHighlight wrong = KeyHighlight._('wrong');
}

class KeyboardPainter extends CustomPainter {
  /// 白键标准宽度（逻辑像素）
  static const double whiteKeyWidth = 60.0;

  /// 键盘最低/最高 midi（A0–C8）
  final int minMidi;
  final int maxMidi;

  /// midi → 高亮种类（可叠加 pressed+expected）
  final Map<int, Set<KeyHighlight>> highlights;

  /// 是否显示 C 音标注
  final bool showLabels;

  /// 高亮 C4（中央 C）
  final bool markMiddleC;

  KeyboardPainter({
    this.minMidi = kMidiMin,
    this.maxMidi = kMidiMax,
    this.highlights = const {},
    this.showLabels = true,
    this.markMiddleC = true,
  });

  /// 全键盘总宽度
  double get totalWidth {
    int whiteCount = 0;
    for (int m = minMidi; m <= maxMidi; m++) {
      if (isWhiteKey(m)) whiteCount++;
    }
    return whiteCount * whiteKeyWidth;
  }

  /// 生成全部键的矩形（供命中测试共用）
  List<KeySpec> keySpecs(Size size) {
    final List<KeySpec> specs = [];
    final double height = size.height;
    double whiteRight = 0;
    int lastWhiteMidi = -1;
    for (int m = minMidi; m <= maxMidi; m++) {
      if (isWhiteKey(m)) {
        final Rect r = Rect.fromLTWH(whiteRight, 0, whiteKeyWidth, height);
        specs.add(KeySpec(m, false, r));
        whiteRight += whiteKeyWidth;
        lastWhiteMidi = m;
      } else if (lastWhiteMidi >= 0) {
        // 黑键位于左侧白键右边界，居中
        final double bw = whiteKeyWidth * 0.62;
        final double bx = whiteRight - bw / 2;
        specs.add(KeySpec(m, true, Rect.fromLTWH(bx, 0, bw, height * 0.62)));
      }
    }
    return specs;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final List<KeySpec> specs = keySpecs(size);
    for (final KeySpec k in specs) {
      final Set<KeyHighlight> h = highlights[k.midi] ?? {};
      if (k.isBlack) {
        _drawBlack(canvas, k, h);
      } else {
        _drawWhite(canvas, k, h);
      }
    }
  }

  void _drawWhite(Canvas canvas, KeySpec k, Set<KeyHighlight> h) {
    final Rect r = k.rect;
    Color fill = Colors.white;
    if (h.contains(KeyHighlight.wrong)) {
      fill = const Color(0xFFFFCDD2);
    } else if (h.contains(KeyHighlight.correct)) {
      fill = const Color(0xFFC8E6C9);
    } else if (h.contains(KeyHighlight.expected)) {
      fill = const Color(0xFFFFE0B2);
    } else if (h.contains(KeyHighlight.pressed)) {
      fill = const Color(0xFFBBDEFB);
    }
    final Paint p = Paint()..color = fill;
    canvas.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(5)), p);
    final Paint border = Paint()
      ..color = Colors.black38
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    canvas.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(5)), border);

    if (showLabels) {
      final NoteInfo info = midiToNote(k.midi);
      final bool isC = info.letter == 0 && info.alter == 0;
      final bool isMiddleC = k.midi == 60;
      if (isC) {
        final bool emphasized = markMiddleC && isMiddleC;
        final TextSpan span = TextSpan(
          text: isMiddleC ? 'C4' : info.name,
          style: TextStyle(
            fontSize: emphasized ? 13 : 11,
            color: isMiddleC ? const Color(0xFFE65100) : Colors.black45,
            fontWeight: emphasized ? FontWeight.bold : FontWeight.w500,
          ),
        );
        final TextPainter tp = TextPainter(textSpan: span, textDirection: TextDirection.ltr)
          ..layout();
        tp.paint(canvas, Offset(r.center.dx - tp.width / 2, r.bottom - tp.height - 6));
      }
    }
  }

  void _drawBlack(Canvas canvas, KeySpec k, Set<KeyHighlight> h) {
    final Rect r = k.rect;
    Color fill = const Color(0xFF37474F);
    if (h.contains(KeyHighlight.wrong)) {
      fill = const Color(0xFFD32F2F);
    } else if (h.contains(KeyHighlight.correct)) {
      fill = const Color(0xFF2E7D32);
    } else if (h.contains(KeyHighlight.expected)) {
      fill = const Color(0xFFF57C00);
    } else if (h.contains(KeyHighlight.pressed)) {
      fill = const Color(0xFF1976D2);
    }
    final Paint p = Paint()..color = fill;
    canvas.drawRRect(
      RRect.fromRectAndCorners(r,
          topLeft: const Radius.circular(3), topRight: const Radius.circular(3)),
      p,
    );
  }

  @override
  bool shouldRepaint(KeyboardPainter oldDelegate) =>
      oldDelegate.highlights != highlights ||
      oldDelegate.minMidi != minMidi ||
      oldDelegate.maxMidi != maxMidi;
}

/// 键盘命中测试：坐标 → midi（-1 无键）
int hitTestMidi(Offset local, Size size, int minMidi, int maxMidi) {
  final List<KeySpec> specs = KeyboardPainter(minMidi: minMidi, maxMidi: maxMidi)
      .keySpecs(size);
  // 先测黑键（在上层）
  for (final KeySpec k in specs) {
    if (k.isBlack && k.rect.contains(local)) return k.midi;
  }
  for (final KeySpec k in specs) {
    if (!k.isBlack && k.rect.contains(local)) return k.midi;
  }
  return -1;
}
