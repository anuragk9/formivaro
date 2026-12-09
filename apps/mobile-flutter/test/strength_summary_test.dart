import 'package:flutter_test/flutter_test.dart';
import 'package:formivaro/src/strength_summary.dart';

void main() {
  test('period summary groups by stable ID and uses heaviest load', () {
    Map<String, dynamic> row(String id, String date, int reps, num kg) => {
      'exerciseId': id,
      'exerciseName': id,
      'date': date,
      'reps': reps,
      'weightKg': kg,
    };
    final result = summarizeStrength([
      row('bench', '2026-12-09', 8, 40),
      row('bench', '2026-12-09', 10, 40),
      row('bench', '2026-12-08', 12, 35),
      row('row', '2026-12-08', 15, 50),
    ]);
    final bench = result.firstWhere((x) => x.id == 'bench');
    expect(bench.maxKg, 40);
    expect(bench.repsAtMax, 10);
    expect(bench.totalReps, 30);
    expect(bench.sets, 3);
    expect(bench.dailyMax, {'2026-12-09': 40.0, '2026-12-08': 35.0});
    expect(result.length, 2);
  });
  test('empty history has no strength record', () {
    expect(summarizeStrength([]), isEmpty);
  });
}
