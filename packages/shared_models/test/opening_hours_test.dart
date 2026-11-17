import 'package:flutter_test/flutter_test.dart';
import 'package:shared_models/shared_models.dart';

void main() {
  // 3 November 2026 is a Tuesday.
  DateTime at(int day, int hour, int minute) =>
      DateTime(2026, 11, day, hour, minute);

  group('WeeklyHours.isOpenAt', () {
    final hours = WeeklyHours.standard()
        .withDay('tue', const DayHours(open: '09:00', close: '23:00'))
        .withDay('wed', const DayHours(open: '18:00', close: '02:00'))
        .withDay('thu', const DayHours(closed: true))
        .withDay('fri', const DayHours(closed: true));

    test('opens and closes on time during the day', () {
      expect(hours.isOpenAt(at(3, 8, 59)), isFalse);
      expect(hours.isOpenAt(at(3, 9, 0)), isTrue);
      expect(hours.isOpenAt(at(3, 22, 59)), isTrue);
      expect(hours.isOpenAt(at(3, 23, 0)), isFalse);
    });

    test('hours past midnight carry into the next day', () {
      expect(hours.isOpenAt(at(4, 17, 59)), isFalse);
      expect(hours.isOpenAt(at(4, 23, 30)), isTrue);
      // Thursday is closed, but Wednesday night runs until 02:00.
      expect(hours.isOpenAt(at(5, 1, 59)), isTrue);
      expect(hours.isOpenAt(at(5, 2, 0)), isFalse);
      expect(hours.isOpenAt(at(5, 12, 0)), isFalse);
    });

    test('next opening skips closed days', () {
      // Thursday noon: Thursday and Friday closed, Saturday opens at 09:00.
      expect(hours.nextOpening(at(5, 12, 0)), at(7, 9, 0));
    });

    test('next change finds the end of a shift and the next start', () {
      DateTime wall(int day, int hour, int minute) =>
          DateTime.utc(2026, 11, day, hour, minute);
      // Tuesday noon, working: the shift ends at 23:00.
      expect(hours.nextChange(wall(3, 12, 0)), wall(3, 23, 0));
      // Tuesday 23:30, off: Wednesday's shift starts at 18:00.
      expect(hours.nextChange(wall(3, 23, 30)), wall(4, 18, 0));
      // Wednesday 23:30, working past midnight: it ends Thursday 02:00.
      expect(hours.nextChange(wall(4, 23, 30)), wall(5, 2, 0));
      // Algeria 23:00 is 22:00 UTC.
      expect(
        WeeklyHours.fromAlgeria(wall(3, 23, 0)),
        DateTime.utc(2026, 11, 3, 22, 0),
      );
    });

    test('drivers: manual stays online until switched off; scheduled follows hours unless overridden', () {
      final base = Driver(
        id: 'd',
        name: 'n',
        email: 'e',
        phone: 'p',
        vehicleType: 'bike',
        licenseNumber: 'x',
        createdAt: DateTime.utc(2026),
        updatedAt: DateTime.utc(2026),
      );
      // Tuesday 12:00 Algeria is 11:00 UTC; 23:30 Algeria is 22:30 UTC.
      final working = DateTime.utc(2026, 11, 3, 11, 0);
      final off = DateTime.utc(2026, 11, 3, 22, 30);
      expect(base.wantsToWork(off), isTrue);
      expect(base.copyWith(manualOffline: true).wantsToWork(off), isFalse);

      final scheduled = base.copyWith(
        availabilityMode: AvailabilityMode.scheduled,
        workHours: hours,
      );
      expect(scheduled.wantsToWork(working), isTrue);
      expect(scheduled.wantsToWork(off), isFalse);
      final online = scheduled.copyWith(
        overrideOnline: true,
        overrideUntil: off.add(const Duration(hours: 1)),
      );
      expect(online.wantsToWork(off), isTrue);
      expect(online.copyWith(clearOverride: true).wantsToWork(off), isFalse);
    });

    test('round-trips through a Firestore map', () {
      final copy = WeeklyHours.fromMap(hours.toMap());
      expect(copy.day('wed').open, '18:00');
      expect(copy.day('thu').closed, isTrue);
    });
  });
}
