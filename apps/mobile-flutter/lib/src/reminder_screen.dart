import 'dart:io';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

// These IDs belong only to Formivaro's reminder screen. Keep the original
// hydration ID in the cleanup set so upgrading cannot leave duplicate alerts.
const _legacyWaterId = 6200;
const _workoutFirstId = 6210;
const _waterFirstId = 6230;
const _maxWaterSlots = 28;
const _days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _frequencies = <int, String>{
  0: 'Once a day',
  30: 'Every 30 minutes',
  60: 'Every hour',
  120: 'Every 2 hours',
  180: 'Every 3 hours',
};
const _firstMinute = 7 * 60;
const _lastMinute = 21 * 60 - 1;

bool _allowedMinute(int minute) =>
    minute >= _firstMinute && minute <= _lastMinute;
bool _isWorkout(int id) => id >= _workoutFirstId && id < _workoutFirstId + 7;
bool _isWater(int id) =>
    id == _legacyWaterId ||
    (id >= _waterFirstId && id < _waterFirstId + _maxWaterSlots);
bool _isOwn(int id) => _isWater(id) || _isWorkout(id);
int _minuteOf(TimeOfDay t) => t.hour * 60 + t.minute;
TimeOfDay _timeOf(int minute) =>
    TimeOfDay(hour: minute ~/ 60, minute: minute % 60);
String _clock(int minute) =>
    '${(minute ~/ 60).toString().padLeft(2, '0')}:${(minute % 60).toString().padLeft(2, '0')}';

/// Inclusive end time, same calendar day only. Zero denotes once daily.
List<int> hydrationSlots(int start, int end, int interval) {
  if (!_allowedMinute(start) ||
      !_allowedMinute(end) ||
      !_frequencies.containsKey(interval) ||
      (interval != 0 && end < start)) {
    throw ArgumentError('Invalid hydration schedule');
  }
  if (interval == 0) return [start];
  return [for (var minute = start; minute <= end; minute += interval) minute];
}

/// Use calendar dates instead of adding 24 hours across DST changes.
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
      (weekday != null && (weekday < 1 || weekday > 7))) {
    throw ArgumentError('Invalid reminder time');
  }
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

// Pending notification payloads preserve schedule choices across app restarts.
// Legacy payloads contain only HH:mm and zone. No account or health data.
class ReminderPayload {
  const ReminderPayload(
    this.minute,
    this.zone, {
    this.start,
    this.end,
    this.interval,
  });
  final int minute;
  final String zone;
  final int? start, end, interval;
  String encode() =>
      '${_clock(minute)} · $zone${interval == null ? '' : ' · hydration:$start:$end:$interval'}';
  static ReminderPayload? parse(String? raw) {
    if (raw == null) return null;
    final parts = raw.split(' · ');
    if (parts.length < 2 ||
        parts.length > 3 ||
        parts[1].isEmpty ||
        !RegExp(r'^\d{2}:\d{2}$').hasMatch(parts[0]))
      return null;
    final h = int.parse(parts[0].substring(0, 2));
    final m = int.parse(parts[0].substring(3));
    if (h < 7 || h > 20 || m > 59) return null;
    final minute = h * 60 + m;
    if (parts.length == 2) return ReminderPayload(minute, parts[1]);
    final fields = parts[2].split(':');
    if (fields.length != 4 || fields[0] != 'hydration') return null;
    final start = int.tryParse(fields[1]);
    final end = int.tryParse(fields[2]);
    final interval = int.tryParse(fields[3]);
    if (start == null || end == null || interval == null) return null;
    try {
      if (!hydrationSlots(start, end, interval).contains(minute)) return null;
      return ReminderPayload(
        minute,
        parts[1],
        start: start,
        end: end,
        interval: interval,
      );
    } on ArgumentError {
      return null;
    }
  }
}

class ReminderScreen extends StatefulWidget {
  const ReminderScreen({
    super.key,
    required this.zone,
    required this.preferredDays,
  });
  final String zone;
  final Set<int> preferredDays;
  @override
  State<ReminderScreen> createState() => _ReminderScreenState();
}

class _ReminderScreenState extends State<ReminderScreen> {
  final _plugin = FlutterLocalNotificationsPlugin();
  bool _busy = true, _ready = false, _water = false, _workout = false;
  int _start = 480, _end = 1200, _interval = 60, _workoutMinute = 1080;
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

  Future<void> _refresh({bool restore = false}) async {
    final pending =
        (await _plugin.pendingNotificationRequests())
            .where((p) => _isOwn(p.id))
            .toList()
          ..sort((a, b) => a.id.compareTo(b.id));
    if (!mounted) return;
    setState(() {
      _pending = pending;
      if (!restore) return;
      final water = pending.where((p) => _isWater(p.id)).toList();
      final workouts = pending.where((p) => _isWorkout(p.id)).toList();
      _water = water.isNotEmpty;
      _workout = workouts.isNotEmpty;
      var review = false;
      if (_water) {
        final first = ReminderPayload.parse(water.first.payload);
        if (first != null) {
          _start = first.start ?? first.minute;
          _end = first.end ?? first.minute;
          _interval = first.interval ?? 0;
          final expected = hydrationSlots(_start, _end, _interval);
          final actual = water
              .map((p) => ReminderPayload.parse(p.payload))
              .toList();
          review =
              expected.length != actual.length ||
              actual.any(
                (p) =>
                    p == null ||
                    p.zone != first.zone ||
                    p.start != first.start ||
                    p.end != first.end ||
                    p.interval != first.interval,
              ) ||
              !expected.every(
                (minute) => actual.any((p) => p?.minute == minute),
              );
        } else {
          review = true;
        }
      }
      if (_workout) {
        _selected = workouts.map((p) => p.id - _workoutFirstId).toSet();
        final first = ReminderPayload.parse(workouts.first.payload);
        if (first != null) {
          _workoutMinute = first.minute;
          review =
              review ||
              workouts.any((p) {
                final parsed = ReminderPayload.parse(p.payload);
                return parsed == null ||
                    parsed.minute != first.minute ||
                    parsed.zone != first.zone;
              });
        } else {
          review = true;
        }
      }
      if (pending.any(
        (p) => ReminderPayload.parse(p.payload)?.zone != widget.zone,
      )) {
        _message =
            'Saved reminders may use an older time zone. Review and save to use ${widget.zone}.';
      } else if (review) {
        _message =
            'The saved schedule is incomplete or inconsistent. Review the settings and save again.';
      }
    });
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
      await _refresh(restore: true);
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

  Future<void> _choose(String field) async {
    final initial = field == 'start'
        ? _start
        : field == 'end'
        ? _end
        : _workoutMinute;
    final t = await showTimePicker(
      context: context,
      initialTime: _timeOf(initial),
    );
    if (!mounted || t == null) return;
    final minute = _minuteOf(t);
    if (!_allowedMinute(minute)) {
      setState(
        () => _message =
            'Choose a time from 07:00 to 20:59. Night hours are reserved for quiet time.',
      );
      return;
    }
    if (field == 'end' && minute < _start) {
      setState(() => _message = 'End time must be at or after the start time.');
      return;
    }
    setState(() {
      if (field == 'start') {
        _start = minute;
        if (_end < _start) _end = _start;
      } else if (field == 'end') {
        _end = minute;
      } else {
        _workoutMinute = minute;
      }
      _message = '';
    });
  }

  Future<void> _cancelOwn() async {
    final pending = await _plugin.pendingNotificationRequests();
    for (final p in pending.where((p) => _isOwn(p.id))) {
      await _plugin.cancel(id: p.id);
    }
  }

  Future<void> _schedule(
    int id,
    ReminderPayload payload, {
    int? weekday,
  }) async {
    final time = _timeOf(payload.minute);
    final next = nextReminder(
      tz.TZDateTime.now(tz.getLocation(widget.zone)),
      time.hour,
      time.minute,
      weekday: weekday,
    );
    await _plugin.zonedSchedule(
      id: id,
      title: 'Formivaro',
      body: weekday == null
          ? 'Time for a hydration check-in.'
          : 'Time for your workout check-in.',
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
      payload: payload.encode(),
    );
  }

  Future<void> _save({bool clear = false}) async {
    if (_busy || !_ready) return;
    if (!clear && _workout && _selected.isEmpty) {
      setState(() => _message = 'Select at least one workout day.');
      return;
    }
    final slots = !clear && _water
        ? hydrationSlots(_start, _end, _interval)
        : <int>[];
    final desired = <int, ReminderPayload>{
      for (var i = 0; i < slots.length; i++)
        _waterFirstId + i: ReminderPayload(
          slots[i],
          widget.zone,
          start: _start,
          end: _end,
          interval: _interval,
        ),
      if (!clear && _workout)
        for (final day in _selected)
          _workoutFirstId + day: ReminderPayload(_workoutMinute, widget.zone),
    };
    setState(() {
      _busy = true;
      _message = '';
    });
    try {
      if (desired.isNotEmpty && !await _permission()) {
        if (mounted)
          setState(
            () => _message =
                'Notification permission was not granted. Existing schedules were not changed.',
          );
        return;
      }
      final pending = await _plugin.pendingNotificationRequests();
      if (Platform.isIOS &&
          desired.isNotEmpty &&
          pending.where((p) => !_isOwn(p.id)).length + desired.length > 64) {
        if (mounted)
          setState(
            () => _message =
                'Too many pending iOS notifications. Choose fewer reminders. Existing schedules were not changed.',
          );
        return;
      }
      await _cancelOwn();
      for (final entry in desired.entries) {
        await _schedule(
          entry.key,
          entry.value,
          weekday: _isWorkout(entry.key)
              ? entry.key - _workoutFirstId + 1
              : null,
        );
      }
      await _refresh();
      if (!mounted) return;
      final matches =
          _pending.length == desired.length &&
          _pending.every((p) => desired[p.id]?.encode() == p.payload);
      setState(() {
        if (clear && matches) {
          _water = false;
          _workout = false;
        }
        _message = !matches
            ? 'The pending schedule does not match your settings. Review the list, clear or retry.'
            : clear
            ? 'Reminders cleared on this device.'
            : 'Schedule saved: ${slots.length} hydration reminders per day. Delivery depends on OS settings.';
      });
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
  Widget build(BuildContext context) {
    final slots = _water ? hydrationSlots(_start, _end, _interval) : <int>[];
    return PopScope(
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
                'Optional reminders stay on this device, even after sign-out. Clear them here or in system settings. Times use ${widget.zone}. Review after travel or a time-zone change.',
              ),
              const SizedBox(height: 12),
              if (_busy) const LinearProgressIndicator(),
              if (_message.isNotEmpty) Text(_message),
              const SizedBox(height: 12),
              const Text('Replace schedule'),
              const Text(
                'Quiet hours: 21:00–07:00. Saving replaces the existing schedule.',
              ),
              SwitchListTile(
                title: const Text('Hydration reminders'),
                value: _water,
                onChanged: _busy || !_ready
                    ? null
                    : (v) => setState(() => _water = v),
              ),
              if (_water) ...[
                DropdownButton<int>(
                  isExpanded: true,
                  value: _interval,
                  items: [
                    for (final entry in _frequencies.entries)
                      DropdownMenuItem<int>(
                        value: entry.key,
                        child: Text(entry.value),
                      ),
                  ],
                  onChanged: _busy || !_ready
                      ? null
                      : (v) {
                          if (v != null)
                            setState(() {
                              _interval = v;
                              if (_end < _start) _end = _start;
                              _message = '';
                            });
                        },
                ),
                OutlinedButton(
                  onPressed: _busy ? null : () => _choose('start'),
                  child: Text(
                    '${_interval == 0 ? 'Reminder time' : 'Start time'}: ${_timeOf(_start).format(context)}',
                  ),
                ),
                if (_interval != 0)
                  OutlinedButton(
                    onPressed: _busy ? null : () => _choose('end'),
                    child: Text('End time: ${_timeOf(_end).format(context)}'),
                  ),
                Text(
                  '${slots.length} hydration reminder${slots.length == 1 ? '' : 's'} per day',
                ),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    for (final minute in slots)
                      Chip(label: Text(_timeOf(minute).format(context))),
                  ],
                ),
              ],
              const Divider(),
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
                  onPressed: _busy ? null : () => _choose('workout'),
                  child: Text(_timeOf(_workoutMinute).format(context)),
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
              const Divider(),
              Text('Scheduled on this device (${_pending.length})'),
              if (_pending.isEmpty) const Text('No scheduled reminders found.'),
              for (final p in _pending)
                ListTile(
                  title: Text(
                    _isWater(p.id)
                        ? 'Hydration'
                        : 'Workout · ${_days[p.id - _workoutFirstId]}',
                  ),
                  subtitle: Text(_summary(p.payload)),
                ),
            ],
          ),
        ),
      ),
    );
  }

  String _summary(String? raw) {
    final p = ReminderPayload.parse(raw);
    return p == null
        ? 'Time unavailable — review schedule'
        : '${_clock(p.minute)} · ${p.zone}';
  }
}
