/// Opening hours for one day, as 24-hour "HH:mm" times in Algeria time.
/// A [close] at or before [open] runs past midnight (18:00 to 02:00).
class DayHours {
  final bool closed;
  final String open;
  final String close;

  const DayHours({
    this.closed = false,
    this.open = '09:00',
    this.close = '23:00',
  });

  factory DayHours.fromMap(Map<String, dynamic>? map) {
    if (map == null) return const DayHours(closed: true);
    return DayHours(
      closed: map['closed'] == true,
      open: _validTime(map['open']) ?? '09:00',
      close: _validTime(map['close']) ?? '23:00',
    );
  }

  Map<String, dynamic> toMap() => {
    'closed': closed,
    'open': open,
    'close': close,
  };

  DayHours copyWith({bool? closed, String? open, String? close}) => DayHours(
    closed: closed ?? this.closed,
    open: open ?? this.open,
    close: close ?? this.close,
  );

  int get openMinutes => minutesOf(open);
  int get closeMinutes => minutesOf(close);
  bool get overnight => closeMinutes <= openMinutes;

  static int minutesOf(String time) {
    final parts = time.split(':');
    return int.parse(parts[0]) * 60 + int.parse(parts[1]);
  }

  static String? _validTime(Object? value) {
    if (value is! String) return null;
    return RegExp(r'^([01]\d|2[0-3]):[0-5]\d$').hasMatch(value) ? value : null;
  }
}

/// A store's weekly schedule. Days are keyed by the first three letters of
/// the English day name; Algeria's week is shown starting on Saturday.
class WeeklyHours {
  static const dayKeys = ['sat', 'sun', 'mon', 'tue', 'wed', 'thu', 'fri'];
  static const dayNames = {
    'sat': 'Saturday',
    'sun': 'Sunday',
    'mon': 'Monday',
    'tue': 'Tuesday',
    'wed': 'Wednesday',
    'thu': 'Thursday',
    'fri': 'Friday',
  };

  final Map<String, DayHours> days;

  const WeeklyHours(this.days);

  /// Every day 09:00 to 23:00, as a starting point.
  factory WeeklyHours.standard() =>
      WeeklyHours({for (final key in dayKeys) key: const DayHours()});

  factory WeeklyHours.fromMap(Map<String, dynamic> map) => WeeklyHours({
    for (final key in dayKeys)
      key: DayHours.fromMap((map[key] as Map?)?.cast<String, dynamic>()),
  });

  Map<String, dynamic> toMap() => {
    for (final key in dayKeys)
      key: (days[key] ?? const DayHours(closed: true)).toMap(),
  };

  DayHours day(String key) => days[key] ?? const DayHours(closed: true);

  WeeklyHours withDay(String key, DayHours hours) =>
      WeeklyHours({...days, key: hours});

  /// Algeria is on UTC+1 all year.
  static DateTime algeriaNow() =>
      DateTime.now().toUtc().add(const Duration(hours: 1));

  /// Day key for a DateTime's weekday (Dart: Monday = 1 ... Sunday = 7).
  static String keyOf(DateTime time) =>
      const ['mon', 'tue', 'wed', 'thu', 'fri', 'sat', 'sun'][time.weekday - 1];

  /// Whether the schedule says the store is open at [time] (Algeria time).
  bool isOpenAt(DateTime time) {
    final minutes = time.hour * 60 + time.minute;
    final today = day(keyOf(time));
    if (!today.closed) {
      if (today.overnight) {
        if (minutes >= today.openMinutes) return true;
      } else if (minutes >= today.openMinutes && minutes < today.closeMinutes) {
        return true;
      }
    }
    // Last night's hours may run past midnight into today.
    final yesterday = day(keyOf(time.subtract(const Duration(days: 1))));
    return !yesterday.closed &&
        yesterday.overnight &&
        minutes < yesterday.closeMinutes;
  }

  /// The real instant for an Algeria wall-clock time from [algeriaNow].
  static DateTime fromAlgeria(DateTime wallClock) => DateTime.utc(
    wallClock.year,
    wallClock.month,
    wallClock.day,
    wallClock.hour,
    wallClock.minute,
  ).subtract(const Duration(hours: 1));

  /// The next moment after [time] (Algeria time) when the schedule switches
  /// between open and closed, within a week; null when it never does.
  DateTime? nextChange(DateTime time) {
    final openNow = isOpenAt(time);
    final candidates = <DateTime>[];
    for (var offset = -1; offset <= 7; offset++) {
      final date = DateTime.utc(time.year, time.month, time.day + offset);
      final hours = day(keyOf(date));
      if (hours.closed) continue;
      candidates
        ..add(date.add(Duration(minutes: hours.openMinutes)))
        ..add(
          date.add(
            Duration(
              minutes: hours.closeMinutes + (hours.overnight ? 24 * 60 : 0),
            ),
          ),
        );
    }
    candidates.sort();
    for (final candidate in candidates) {
      if (candidate.isAfter(time) && isOpenAt(candidate) != openNow) {
        return candidate;
      }
    }
    return null;
  }

  /// The next time the store opens after [time], within a week.
  DateTime? nextOpening(DateTime time) {
    for (var offset = 0; offset <= 7; offset++) {
      final date = DateTime(time.year, time.month, time.day + offset);
      final hours = day(keyOf(date));
      if (hours.closed) continue;
      final opening = date.add(Duration(minutes: hours.openMinutes));
      if (opening.isAfter(time)) return opening;
    }
    return null;
  }
}
