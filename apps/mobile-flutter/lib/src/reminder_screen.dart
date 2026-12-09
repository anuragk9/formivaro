import 'dart:io';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

// Device-level reminders, not synced with accounts. No health or identity data in payloads.
const _waterId = 6200;
const _workoutFirstId = 6210;
const _ids = [_waterId, 6210, 6211, 6212, 6213, 6214, 6215, 6216];
const _days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

/// Construct by local calendar dates (rather than adding 24 hours across DST).
tz.TZDateTime nextReminder(
  tz.TZDateTime now,
  int hour,
  int minute, {
  int? weekday,
}) {
  if (hour < 7 ||
      hour > 20 ||
      minute < 0 ||
      minute > 59 ||
      (weekday != null && (weekday < 1 || weekday > 7)))
    throw ArgumentError('Invalid reminder time');
  for (var i = 0; i <= 7; i++) {
    final candidate = tz.TZDateTime(
      now.location,
      now.year,
      now.month,
      now.day + i,
      hour,
      minute,
    );
    if (candidate.isAfter(now) &&
        (weekday == null || candidate.weekday == weekday))
      return candidate;
  }
  throw StateError('No matching date');
}

class ReminderScreen extends StatefulWidget {
  const ReminderScreen({
    super.key,
    required this.zone,
    required this.preferredDays,
  });
  final String zone;
  final Set<int> preferredDays; // zero-based Monday through Sunday
  @override
  State<ReminderScreen> createState() => _ReminderScreenState();
}

class _ReminderScreenState extends State<ReminderScreen> {
  final _plugin = FlutterLocalNotificationsPlugin();
  bool _busy = true, _ready = false, _water = false, _workout = false;
  TimeOfDay _waterTime = const TimeOfDay(hour: 10, minute: 0),
      _workoutTime = const TimeOfDay(hour: 18, minute: 0);
  late Set<int> _selected = {
    ...widget.preferredDays.where((d) => d >= 0 && d <= 6),
  };
  List<PendingNotificationRequest> _pending = [];
  String _message = '';
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _refresh() async {
    final pending = (await _plugin.pendingNotificationRequests())
        .where((p) => _ids.contains(p.id))
        .toList();
    if (!mounted) return;
    setState(() => _pending = pending);
  }

  Future<void> _load() async {
    try {
      if (!Platform.isIOS && !Platform.isAndroid)
        throw UnsupportedError('Mobile devices only');
      tzdata.initializeTimeZones();
      tz.getLocation(widget.zone);
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
          iOS: DarwinInitializationSettings(
            requestAlertPermission: false,
            requestSoundPermission: false,
            requestBadgePermission: false,
          ),
        ),
      );
      await _refresh();
      if (mounted) setState(() => _ready = true);
    } catch (_) {
      if (mounted)
        setState(
          () => _message =
              'Notifications could not be initialized. Verify native setup and the account time zone.',
        );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<bool> _permission() async {
    if (Platform.isIOS)
      return await _plugin
              .resolvePlatformSpecificImplementation<
                IOSFlutterLocalNotificationsPlugin
              >()
              ?.requestPermissions(alert: true, sound: true, badge: false) ??
          false;
    return await _plugin
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >()
            ?.requestNotificationsPermission() ??
        false;
  }

  Future<void> _choose(bool water) async {
    final t = await showTimePicker(
      context: context,
      initialTime: water ? _waterTime : _workoutTime,
    );
    if (!mounted || t == null) return;
    if (t.hour < 7 || t.hour > 20) {
      setState(
        () => _message =
            'Choose a time from 07:00 to 20:59. Night hours are reserved for quiet time.',
      );
      return;
    }
    setState(() {
      if (water) {
        _waterTime = t;
      } else {
        _workoutTime = t;
      }
      _message = '';
    });
  }

  Future<void> _cancelOwn() async {
    for (final id in _ids) {
      await _plugin.cancel(id: id);
    }
  }

  Future<void> _schedule(int id, TimeOfDay time, {int? weekday}) async {
    final next = nextReminder(
      tz.TZDateTime.now(tz.getLocation(widget.zone)),
      time.hour,
      time.minute,
      weekday: weekday,
    );
    await _plugin.zonedSchedule(
      id: id,
      title: 'Formivaro',
      body: 'Time for your wellness check-in.',
      scheduledDate: next,
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          'formivaro_reminders',
          'Wellness reminders',
          channelDescription: 'Optional local wellness reminders',
        ),
        iOS: DarwinNotificationDetails(),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: weekday == null
          ? DateTimeComponents.time
          : DateTimeComponents.dayOfWeekAndTime,
      payload:
          '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')} · ${widget.zone}',
    );
  }

  Future<void> _save({bool clear = false}) async {
    if (_busy || !_ready) return;
    if (!clear && _workout && _selected.isEmpty) {
      setState(() => _message = 'Select at least one workout day.');
      return;
    }
    setState(() {
      _busy = true;
      _message = '';
    });
    try {
      if (!clear && (_water || _workout) && !await _permission()) {
        if (mounted)
          setState(
            () => _message =
                'Notification permission was not granted. Existing schedules were not changed.',
          );
        return;
      }
      await _cancelOwn();
      if (!clear) {
        if (_water) await _schedule(_waterId, _waterTime);
        if (_workout) {
          for (final day in _selected) {
            await _schedule(
              _workoutFirstId + day,
              _workoutTime,
              weekday: day + 1,
            );
          }
        }
      }
      await _refresh();
      if (mounted)
        setState(
          () => _message = clear
              ? 'Reminders cleared on this device.'
              : 'Schedule saved on this device. Delivery depends on OS settings.',
        );
    } catch (_) {
      try {
        await _refresh();
      } catch (_) {}
      if (mounted)
        setState(
          () => _message =
              'Could not complete the schedule. Some reminders may remain; check the list and clear or retry.',
        );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_busy,
    child: Scaffold(
      appBar: AppBar(title: const Text('Reminders')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              'Your routine, your choice',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 12),
            Text(
              'Optional reminders stay on this device, even after sign-out. They contain no account or health records. Clear them here or disable notifications in system settings. Times use ${widget.zone}; review after travel or a time-zone change.',
            ),
            const SizedBox(height: 12),
            if (_busy) const LinearProgressIndicator(),
            if (_message.isNotEmpty) Text(_message),
            const SizedBox(height: 12),
            const Text('Scheduled on this device'),
            if (_pending.isEmpty) const Text('No scheduled reminders found.'),
            for (final p in _pending)
              ListTile(
                title: Text(
                  p.id == _waterId
                      ? 'Hydration'
                      : 'Workout · ${_days[p.id - _workoutFirstId]}',
                ),
                subtitle: Text(p.payload ?? 'Time unavailable'),
              ),
            const Divider(),
            const Text('Replace schedule'),
            const Text(
              'Select the reminders you want. Saving replaces the existing schedule. Quiet time: 21:00–07:00.',
            ),
            SwitchListTile(
              title: const Text('Daily hydration reminder'),
              value: _water,
              onChanged: _busy || !_ready
                  ? null
                  : (v) => setState(() => _water = v),
            ),
            if (_water)
              OutlinedButton(
                onPressed: _busy ? null : () => _choose(true),
                child: Text(_waterTime.format(context)),
              ),
            SwitchListTile(
              title: const Text('Workout reminders'),
              value: _workout,
              onChanged: _busy || !_ready
                  ? null
                  : (v) => setState(() => _workout = v),
            ),
            if (_workout) ...[
              Wrap(
                spacing: 6,
                children: [
                  for (var i = 0; i < 7; i++)
                    FilterChip(
                      label: Text(_days[i]),
                      selected: _selected.contains(i),
                      onSelected: _busy
                          ? null
                          : (v) => setState(() {
                              if (v) {
                                _selected.add(i);
                              } else {
                                _selected.remove(i);
                              }
                            }),
                    ),
                ],
              ),
              OutlinedButton(
                onPressed: _busy ? null : () => _choose(false),
                child: Text(_workoutTime.format(context)),
              ),
            ],
            FilledButton(
              onPressed: _busy || !_ready ? null : () => _save(),
              child: const Text('Save schedule'),
            ),
            OutlinedButton(
              onPressed: _busy || !_ready ? null : () => _save(clear: true),
              child: const Text('Clear all Formivaro reminders'),
            ),
          ],
        ),
      ),
    ),
  );
}
