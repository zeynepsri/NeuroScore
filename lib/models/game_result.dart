import 'dart:convert';

class GameResult {
  final String gameId;
  final DateTime timestamp;
  final String difficulty;
  final int durationMs;

  final Map<String, dynamic> metrics;

  final Map<String, dynamic> derivedScores;

  GameResult({
    required this.gameId,
    required this.timestamp,
    required this.difficulty,
    required this.durationMs,
    required this.metrics,
    required this.derivedScores,
  });

  Map<String, dynamic> toJson() => {
    "gameId": gameId,
    "timestamp": timestamp.toIso8601String(),
    "difficulty": difficulty,
    "durationMs": durationMs,
    "metrics": metrics,
    "derivedScores": derivedScores,
  };

  String toJsonString({bool pretty = true}) {
    final map = toJson();
    return pretty
        ? const JsonEncoder.withIndent("  ").convert(map)
        : jsonEncode(map);
  }
}
