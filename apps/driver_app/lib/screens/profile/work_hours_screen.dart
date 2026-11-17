import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_models/shared_models.dart';
import 'package:shared_utils/shared_utils.dart';
import 'package:shared_widgets/shared_widgets.dart';

import '../../providers/driver_provider.dart';

/// Settings: how the driver goes online. Manual keeps them online until they
/// switch off; scheduled follows weekly work hours, and the dashboard switch
/// still overrides them until the next shift change.
class WorkHoursScreen extends StatefulWidget {
  const WorkHoursScreen({super.key});

  @override
  State<WorkHoursScreen> createState() => _WorkHoursScreenState();
}

class _WorkHoursScreenState extends State<WorkHoursScreen> {
  late AvailabilityMode _mode;
  late WeeklyHours _hours;
  bool _saving = false;

  String _tr(String text) => AppStrings.translate(context, text);

  @override
  void initState() {
    super.initState();
    final driver = context.read<DriverProvider>().driver;
    _mode = driver?.availabilityMode ?? AvailabilityMode.manual;
    _hours = driver?.workHours ?? WeeklyHours.standard();
  }

  Future<void> _save() async {
    final scheduled = _mode == AvailabilityMode.scheduled;
    if (scheduled &&
        WeeklyHours.dayKeys.every((key) => _hours.day(key).closed)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_tr('Choose at least one working day.')),
          backgroundColor: SnakoColors.harissa,
        ),
      );
      return;
    }
    setState(() => _saving = true);
    try {
      final provider = context.read<DriverProvider>();
      await provider.saveWorkMode(_mode, scheduled ? _hours : null);
      if (!mounted) return;
      final driver = provider.driver;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            driver == null
                ? _tr('Work mode saved')
                : '${_tr('Work mode saved')} · ${WorkModeText.describe(context, driver)}',
          ),
          backgroundColor: SnakoColors.mintTea,
        ),
      );
      Navigator.of(context).pop();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppStrings.format(
              context,
              'Could not save: {error}',
              values: {'error': '$error'},
            ),
          ),
          backgroundColor: SnakoColors.harissa,
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheduled = _mode == AvailabilityMode.scheduled;

    return Scaffold(
      appBar: AppBar(title: Text(_tr('Work mode & hours'))),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: CustomButton(
            text: _tr('Save work mode'),
            onPressed: _saving ? null : _save,
            isLoading: _saving,
            isFullWidth: true,
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          Card(
            child: Column(
              children: [
                RadioListTile<AvailabilityMode>(
                  value: AvailabilityMode.manual,
                  groupValue: _mode,
                  onChanged: (mode) => setState(() => _mode = mode!),
                  secondary: const Icon(Icons.touch_app_outlined),
                  title: Text(_tr('Manual')),
                  subtitle: Text(
                    _tr(
                      'You go online and offline yourself with the switch on the dashboard. You stay online until you switch off.',
                    ),
                  ),
                ),
                const Divider(height: 1),
                RadioListTile<AvailabilityMode>(
                  value: AvailabilityMode.scheduled,
                  groupValue: _mode,
                  onChanged: (mode) => setState(() => _mode = mode!),
                  secondary: const Icon(Icons.calendar_month_outlined),
                  title: Text(_tr('Scheduled')),
                  subtitle: Text(
                    _tr(
                      'Snako puts you online during your work hours and offline outside them (Algeria time). You can still switch online or offline by hand; that lasts until your next shift starts or ends.',
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (scheduled) ...[
            const SizedBox(height: 16),
            Text(
              _tr('Work hours'),
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            WeeklyHoursEditor(
              hours: _hours,
              onChanged: (hours) => setState(() => _hours = hours),
              startLabel: 'Starts at',
              endLabel: 'Ends at',
              onLabel: 'Working',
              offLabel: 'Day off',
            ),
            const SizedBox(height: 8),
            Text(
              _tr(
                'An end time earlier than the start time runs past midnight, for example 18:00 to 02:00.',
              ),
              style: theme.textTheme.bodySmall,
            ),
          ],
          const SizedBox(height: 8),
          Text(
            _tr(
              'While you are on a delivery your status does not change; it follows your work mode after the delivery.',
            ),
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

/// One line saying why the driver is online or offline and until when.
abstract final class WorkModeText {
  static String describe(BuildContext context, Driver driver) {
    String tr(String text) => AppStrings.translate(context, text);
    final now = DateTime.now();
    final online = driver.wantsToWork(now);

    if (!driver.isScheduled) {
      return tr(
        online
            ? 'Manual: online until you switch off'
            : 'Manual: offline until you switch on',
      );
    }

    if (driver.hasOverrideAt(now)) {
      return AppStrings.format(
        context,
        online
            ? 'Online by hand until {time}'
            : 'Offline by hand until {time}',
        values: {'time': _when(context, driver.overrideUntil!)},
      );
    }

    final algeriaNow = WeeklyHours.algeriaNow();
    final change = driver.workHours!.nextChange(algeriaNow);
    if (change == null) {
      return tr(
        online ? 'Scheduled: online all week' : 'Scheduled: no work hours',
      );
    }
    return AppStrings.format(
      context,
      online ? 'Scheduled: online until {time}' : 'Scheduled: next shift {time}',
      values: {'time': _when(context, WeeklyHours.fromAlgeria(change))},
    );
  }

  /// "14:30" today, otherwise "Monday 09:00", in Algeria time.
  static String _when(BuildContext context, DateTime instant) {
    final wall = instant.toUtc().add(const Duration(hours: 1));
    final today = WeeklyHours.algeriaNow();
    String two(int value) => value.toString().padLeft(2, '0');
    final time = '${two(wall.hour)}:${two(wall.minute)}';
    final sameDay =
        wall.year == today.year &&
        wall.month == today.month &&
        wall.day == today.day;
    if (sameDay) return time;
    final day = AppStrings.translate(
      context,
      WeeklyHours.dayNames[WeeklyHours.keyOf(wall)]!,
    );
    return '$day $time';
  }
}
