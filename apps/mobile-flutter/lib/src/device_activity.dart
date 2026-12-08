import 'dart:io';
import 'package:health/health.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

class DeviceActivity {
  const DeviceActivity(this.steps, this.activeKcal);
  final int? steps;
  final double? activeKcal;
}

const deviceActivityEnabled = true;

/// Read only. No uploads, persistent cache, background reads or writes.
Future<DeviceActivity> readDeviceActivity(String zone) async {
  if (!Platform.isIOS && !Platform.isAndroid)
    throw UnsupportedError('Unsupported device');
  final health = Health();
  await health.configure();
  if (Platform.isAndroid) {
    if (!await health.isHealthConnectAvailable())
      throw StateError('Health Connect unavailable');
    await Permission.activityRecognition.request();
  }
  const types = [HealthDataType.STEPS, HealthDataType.ACTIVE_ENERGY_BURNED];
  if (!await health.requestAuthorization(
    types,
    permissions: [HealthDataAccess.READ, HealthDataAccess.READ],
  )) {
    throw StateError('Health authorization unavailable');
  }
  tzdata.initializeTimeZones();
  final loc = tz.getLocation(zone);
  final now = tz.TZDateTime.now(loc);
  final start = tz.TZDateTime(loc, now.year, now.month, now.day);
  final duration = now.difference(start).inSeconds;
  if (duration <= 0) return const DeviceActivity(null, null);
  Future<double?> total(HealthDataType type, HealthDataUnit unit) async {
    try {
      final points = await health.getHealthIntervalDataFromTypes(
        startDate: start,
        endDate: now,
        types: [type],
        interval: duration + 1,
      );
      final values = points
          .where(
            (p) =>
                p.type == type &&
                p.unit == unit &&
                p.value is NumericHealthValue,
          )
          .map((p) => (p.value as NumericHealthValue).numericValue.toDouble())
          .where((n) => n.isFinite && n >= 0)
          .toList();
      // Empty intervals or denied reads are unknown, not zero activity.
      return values.isEmpty ? null : values.fold<double>(0, (a, b) => a + b);
    } catch (_) {
      return null;
    }
  }

  final steps = await total(HealthDataType.STEPS, HealthDataUnit.COUNT);
  final energy = await total(
    HealthDataType.ACTIVE_ENERGY_BURNED,
    HealthDataUnit.KILOCALORIE,
  );
  return DeviceActivity(steps?.round(), energy);
}
