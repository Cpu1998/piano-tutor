/// 我的成绩：各模式最近记录 + 正确率趋势折线。
library;

import 'package:flutter/material.dart';

import '../state/stats_store.dart';

/// 各模式图标。
const Map<String, IconData> _modeIcon = {
  '识谱练习': Icons.music_note,
  '跟弹练习': Icons.piano,
  '听音训练': Icons.hearing,
};

class StatsPage extends StatelessWidget {
  const StatsPage({super.key});

  static const List<String> _modeOrder = [
    '识谱练习',
    '跟弹练习',
    '听音训练',
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('我的成绩'), centerTitle: true),
      body: FutureBuilder<List<StatsRecord>>(
        future: StatsStore().loadAll(),
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          final List<StatsRecord> all = snap.data ?? [];
          if (all.isEmpty) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.emoji_events_outlined,
                      size: 64, color: Colors.amber.shade300),
                  const SizedBox(height: 12),
                  Text('还没有练习记录',
                      style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 4),
                  Text('去练一局，成绩就会出现在这里',
                      style: Theme.of(context)
                          .textTheme
                          .bodySmall
                          ?.copyWith(color: Colors.black45)),
                ],
              ),
            );
          }
          return ListView(
            padding: const EdgeInsets.all(12),
            children: [
              _SummaryCard(all: all),
              for (final String mode in _modeOrder)
                if (all.any((r) => r.mode == mode))
                  _ModeSection(mode: mode, records: all.where((r) => r.mode == mode).toList()),
            ],
          );
        },
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  final List<StatsRecord> all;

  const _SummaryCard({required this.all});

  @override
  Widget build(BuildContext context) {
    final int total = all.length;
    final int ms = all.fold<int>(0, (s, r) => s + r.durationMs);
    final double avg = total == 0
        ? 0
        : all.fold<double>(0, (s, r) => s + r.accuracy) / total;
    final String durationLabel = ms >= 3600000
        ? '${(ms / 3600000).toStringAsFixed(1)} 小时'
        : '${(ms / 60000).toStringAsFixed(0)} 分钟';
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            _cell(context, '$total', '累计练习'),
            _divider(),
            _cell(context, '${(avg * 100).toStringAsFixed(0)}%', '平均正确率'),
            _divider(),
            _cell(context, durationLabel, '累计用时'),
          ],
        ),
      ),
    );
  }

  Widget _cell(BuildContext context, String value, String label) {
    return Expanded(
      child: Column(
        children: [
          Text(value,
              style: Theme.of(context)
                  .textTheme
                  .titleLarge
                  ?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 2),
          Text(label, style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    );
  }

  Widget _divider() => Container(width: 1, height: 32, color: Colors.black12);
}

class _ModeSection extends StatelessWidget {
  final String mode;
  final List<StatsRecord> records;

  const _ModeSection({required this.mode, required this.records});

  @override
  Widget build(BuildContext context) {
    // 折线按时间从旧到新
    final List<StatsRecord> timeline = records.reversed.toList(growable: false);
    return Card(
      margin: const EdgeInsets.only(top: 12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(_modeIcon[mode] ?? Icons.music_note, size: 20),
                const SizedBox(width: 6),
                Text(mode,
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontWeight: FontWeight.bold)),
                const Spacer(),
                Text('最近 ${timeline.length} 次',
                    style: Theme.of(context)
                        .textTheme
                        .bodySmall
                        ?.copyWith(color: Colors.black45)),
              ],
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 90,
              child: _TrendChart(records: timeline),
            ),
            const Divider(height: 24),
            for (final StatsRecord r in records.take(10))
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    Text(_fmtDate(r.date),
                        style: Theme.of(context)
                            .textTheme
                            .bodySmall
                            ?.copyWith(color: Colors.black45)),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(r.detail,
                          maxLines: 1, overflow: TextOverflow.ellipsis),
                    ),
                    Text(
                      '${(r.accuracy * 100).toStringAsFixed(0)}%',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: r.accuracy >= 0.9
                            ? Colors.green.shade700
                            : (r.accuracy >= 0.7
                                ? Colors.orange.shade800
                                : Colors.red.shade400),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  String _fmtDate(DateTime d) =>
      '${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')} '
      '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
}

/// 正确率趋势折线（0–100%）。
class _TrendChart extends StatelessWidget {
  final List<StatsRecord> records;

  const _TrendChart({required this.records});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _TrendPainter(
        values: records.map((r) => r.accuracy).toList(growable: false),
        lineColor: Theme.of(context).colorScheme.primary,
      ),
      size: const Size(double.infinity, 90),
    );
  }
}

class _TrendPainter extends CustomPainter {
  final List<double> values;
  final Color lineColor;

  _TrendPainter({required this.values, required this.lineColor});

  @override
  void paint(Canvas canvas, Size size) {
    final Paint grid = Paint()
      ..color = Colors.black12
      ..strokeWidth = 1;
    // 0%/50%/100% 三条基准线
    for (final double f in [0.0, 0.5, 1.0]) {
      final double y = (size.height - 6) * (1 - f) + 3;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
    if (values.length < 2) {
      if (values.length == 1) {
        final double x = size.width / 2;
        final double y = (size.height - 6) * (1 - values[0]) + 3;
        canvas.drawCircle(Offset(x, y), 4, Paint()..color = lineColor);
      }
      return;
    }
    final Paint line = Paint()
      ..color = lineColor
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round;
    final double dx = size.width / (values.length - 1);
    for (int i = 0; i < values.length - 1; i++) {
      final Offset a = Offset(i * dx, (size.height - 6) * (1 - values[i]) + 3);
      final Offset b =
          Offset((i + 1) * dx, (size.height - 6) * (1 - values[i + 1]) + 3);
      canvas.drawLine(a, b, line);
    }
    final Paint dot = Paint()..color = lineColor;
    for (int i = 0; i < values.length; i++) {
      final Offset p = Offset(i * dx, (size.height - 6) * (1 - values[i]) + 3);
      canvas.drawCircle(p, 3, dot);
    }
  }

  @override
  bool shouldRepaint(_TrendPainter old) =>
      old.values != values || old.lineColor != lineColor;
}
