import 'package:material_ui/material_ui.dart';

/// Ephemeral UI state only. No identity, health permissions or persistence.
class PreviewState extends ChangeNotifier {
  ThemeMode themeMode = ThemeMode.system;
  bool started = false;
  bool adult = false;
  bool onboardingComplete = false;
  String goal = 'General fitness';
  String experience = 'Beginner';
  String equipment = 'Home / no equipment';
  final Set<int> _days = {0, 2, 4};
  int duration = 30;
  int waterMl = 0;
  final List<PreviewMeal> _meals = [];
  List<PreviewMeal> get meals => List.unmodifiable(_meals);
  Set<int> get days => Set.unmodifiable(_days);
  int get calories => _meals.fold(0, (sum, meal) => sum + meal.calories);

  void setTheme(ThemeMode value) {
    themeMode = value;
    notifyListeners();
  }

  void start() {
    started = true;
    notifyListeners();
  }

  void setAdult(bool value) {
    adult = value;
    notifyListeners();
  }

  void setGoal(String value) {
    goal = value;
    notifyListeners();
  }

  void setExperience(String value) {
    experience = value;
    notifyListeners();
  }

  void setEquipment(String value) {
    equipment = value;
    notifyListeners();
  }

  void setDuration(int value) {
    duration = value;
    notifyListeners();
  }

  void toggleDay(int day) {
    if (!_days.remove(day)) _days.add(day);
    notifyListeners();
  }

  void finish() {
    if (!adult || _days.isEmpty) return;
    onboardingComplete = true;
    notifyListeners();
  }

  void addWater() {
    waterMl += 250;
    notifyListeners();
  }

  void removeWater() {
    if (waterMl >= 250) waterMl -= 250;
    notifyListeners();
  }

  void addMeal(String name, int calories) {
    _meals.add(PreviewMeal(name, calories));
    notifyListeners();
  }

  void removeMeal(PreviewMeal meal) {
    _meals.remove(meal);
    notifyListeners();
  }

  void reset() {
    started = false;
    adult = false;
    onboardingComplete = false;
    goal = 'General fitness';
    experience = 'Beginner';
    equipment = 'Home / no equipment';
    _days
      ..clear()
      ..addAll([0, 2, 4]);
    duration = 30;
    waterMl = 0;
    _meals.clear();
    notifyListeners();
  }
}

class PreviewMeal {
  const PreviewMeal(this.name, this.calories);
  final String name;
  final int calories;
}

const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
