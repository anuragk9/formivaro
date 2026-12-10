import 'package:flutter_test/flutter_test.dart';
import 'package:formivaro/src/account_session.dart';
import 'package:formivaro/src/meal_recovery.dart';

class MemoryVault implements SessionVault {
  String? value;
  @override
  Future<String?> read() async => value;
  @override
  Future<void> write(String v) async {
    value = v;
  }

  @override
  Future<void> clear() async {
    value = null;
  }
}

void main() {
  final meal = PendingMeal('owner', 'b3af2d74-2451-4b67-beca-1d7efc000001', {
    'foodId': 'example',
    'date': '2026-12-09',
    'meal': 'LUNCH',
    'grams': 150,
    'expectedVersion': null,
  });
  test('recovery preserves exact payload across instances', () async {
    final vault = MemoryVault();
    await MealRecovery(vault: vault).reserve(meal);
    final recovered = await MealRecovery(vault: vault).read('owner');
    expect(recovered!.encode(), meal.encode());
    await MealRecovery(vault: vault).reserve(meal);
    await MealRecovery(vault: vault).remove(meal);
    expect(await vault.read(), isNull);
  });
  test('different owner cannot read or overwrite pending entry', () async {
    final vault = MemoryVault();
    final queue = MealRecovery(vault: vault);
    await queue.reserve(meal);
    await expectLater(queue.read('other'), throwsFormatException);
    await expectLater(
      queue.reserve(PendingMeal('other', meal.id, meal.data)),
      throwsFormatException,
    );
    expect(await vault.read(), meal.encode());
  });
  test('second different entry cannot replace first', () async {
    final queue = MealRecovery(vault: MemoryVault());
    await queue.reserve(meal);
    await expectLater(
      queue.reserve(
        PendingMeal(meal.owner, meal.id, {...meal.data, 'grams': 200}),
      ),
      throwsStateError,
    );
  });
}
