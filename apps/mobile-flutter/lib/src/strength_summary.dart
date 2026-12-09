/// Summaries are scoped to the returned history window, not lifetime records.
class ExerciseStrength {
  ExerciseStrength(this.id, this.name);
  final String id, name;
  int sets = 0, totalReps = 0, repsAtMax = 0;
  double maxKg = 0;
  final Map<String, double> dailyMax = {};
}

List<ExerciseStrength> summarizeStrength(List<Map<String, dynamic>> rows) {
  final result = <String, ExerciseStrength>{};
  for (final row in rows) {
    final id = row['exerciseId'] as String;
    final item = result.putIfAbsent(
      id,
      () => ExerciseStrength(id, row['exerciseName'] as String),
    );
    final kg = (row['weightKg'] as num).toDouble(),
        reps = row['reps'] as int,
        date = row['date'] as String;
    item.sets++;
    item.totalReps += reps;
    if (kg > item.maxKg) {
      item.maxKg = kg;
      item.repsAtMax = reps;
    } else if (kg == item.maxKg && reps > item.repsAtMax) {
      item.repsAtMax = reps;
    }
    if (kg > (item.dailyMax[date] ?? -1)) item.dailyMax[date] = kg;
  }
  return result.values.toList()..sort((a, b) => a.name.compareTo(b.name));
}
