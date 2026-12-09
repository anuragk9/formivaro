import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;
import '../lib/src/reminder_screen.dart';

void main() {
  setUpAll(tzdata.initializeTimeZones);
  test('all frequency choices with inclusive endpoint', () {
    for (final entry in {0: 1, 30: 25, 60: 13, 120: 7, 180: 5}.entries) {
      final slots = hydrationSlots(480, 1200, entry.key);
      expect(slots.length, entry.value);
      expect(slots.first, 480);
      if (entry.key != 0) expect(slots.last, 1200);
    }
  });
  test('unaligned end and maximum daily schedule', () {
    expect(hydrationSlots(480, 550, 60), [480, 540]);
    expect(hydrationSlots(420, 1259, 30).length, 28);
    expect(hydrationSlots(480, 480, 30), [480]);
  });
  test('invalid windows and intervals rejected', () {
    expect(() => hydrationSlots(419, 1200, 30), throwsArgumentError);
    expect(() => hydrationSlots(480, 1260, 30), throwsArgumentError);
    expect(() => hydrationSlots(480, 420, 60), throwsArgumentError);
    expect(() => hydrationSlots(480, 1200, 15), throwsArgumentError);
  });
  test('old and recurring payloads restore settings', () {
    final old = ReminderPayload.parse('10:00 · Asia/Kolkata')!;
    expect(old.minute, 600);
    expect(old.interval, isNull);
    const newPayload = ReminderPayload(
      540,
      'Asia/Kolkata',
      start: 480,
      end: 1200,
      interval: 60,
    );
    final restored = ReminderPayload.parse(newPayload.encode())!;
    expect(restored.start, 480);
    expect(restored.end, 1200);
    expect(restored.interval, 60);
    expect(restored.minute, 540);
    expect(
      ReminderPayload.parse('09:30 · Asia/Kolkata · hydration:480:1200:60'),
      isNull,
    );
    expect(ReminderPayload.parse('10:60 · UTC'), isNull);
  });
  test('next daily and weekly reminder in IST', () {
    final loc = tz.getLocation('Asia/Kolkata');
    final now = tz.TZDateTime(loc, 2026, 12, 9, 20, 0);
    expect(nextReminder(now, 8, 0), tz.TZDateTime(loc, 2026, 12, 10, 8));
    expect(nextReminder(now, 20, 0), tz.TZDateTime(loc, 2026, 12, 10, 20));
    expect(
      nextReminder(now, 18, 0, weekday: DateTime.wednesday),
      tz.TZDateTime(loc, 2026, 12, 16, 18),
    );
  });
  test('daily schedule stays at local hour across DST', () {
    final loc = tz.getLocation('America/New_York');
    final now = tz.TZDateTime(loc, 2026, 3, 7, 20);
    final next = nextReminder(now, 8, 0);
    expect(next.day, 8);
    expect(next.hour, 8);
    expect(next.timeZoneOffset, const Duration(hours: -4));
  });
}
