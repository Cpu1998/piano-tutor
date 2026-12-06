/// 成绩存储：shared_preferences 持久化。
library;

import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

class StatsRecord {
  final DateTime date;
  final String mode; // 识谱练习 / 跟弹练习 / 听音训练
  final String detail; // 曲目名 / 难度描述
  final double accuracy; // 0..1
  final int durationMs;

  const StatsRecord({
    required this.date,
    required this.mode,
    required this.detail,
    required this.accuracy,
    this.durationMs = 0,
  });

  Map<String, dynamic> toJson() => {
        'd': date.millisecondsSinceEpoch,
        'm': mode,
        't': detail,
        'a': accuracy,
        'ms': durationMs,
      };

  factory StatsRecord.fromJson(Map<String, dynamic> json) => StatsRecord(
        date: DateTime.fromMillisecondsSinceEpoch(json['d'] as int),
        mode: json['m'] as String,
        detail: json['t'] as String,
        accuracy: (json['a'] as num).toDouble(),
        durationMs: json['ms'] as int? ?? 0,
      );
}

class StatsStore {
  static const String _key = 'piano_stats';
  static const int maxPerMode = 20;

  Future<List<StatsRecord>> loadAll() async {
    final prefs = await SharedPreferences.getInstance();
    final String? raw = prefs.getString(_key);
    if (raw == null) return [];
    try {
      final List<dynamic> list = jsonDecode(raw) as List<dynamic>;
      return list
          .map((e) => StatsRecord.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> add(StatsRecord record) async {
    final List<StatsRecord> all = await loadAll();
    all.insert(0, record);
    // 每模式最多保留 20 条
    final Map<String, int> counts = {};
    final List<StatsRecord> kept = [];
    for (final r in all) {
      counts[r.mode] = (counts[r.mode] ?? 0) + 1;
      if (counts[r.mode]! <= maxPerMode) kept.add(r);
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode(kept.map((r) => r.toJson()).toList()));
  }

  /// 麦克风灵敏度阈值（校准结果）
  Future<double> loadMicThreshold() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getDouble('mic_threshold') ?? 0.02;
  }

  Future<void> saveMicThreshold(double v) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('mic_threshold', v);
  }

  Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
  }
}
