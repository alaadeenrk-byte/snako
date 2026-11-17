import 'package:flutter/material.dart';
import 'package:shared_models/shared_models.dart';
import 'package:shared_utils/shared_utils.dart';

/// Edits a weekly schedule, one card per day (Saturday first), with 24-hour
/// time pickers and "copy to all days". Used for a partner's opening hours
/// and a driver's work hours; the labels are translation keys.
class WeeklyHoursEditor extends StatelessWidget {
  final WeeklyHours hours;
  final bool enabled;
  final ValueChanged<WeeklyHours> onChanged;
  final String startLabel;
  final String endLabel;
  final String onLabel;
  final String offLabel;

  const WeeklyHoursEditor({
    super.key,
    required this.hours,
    required this.onChanged,
    this.enabled = true,
    this.startLabel = 'Opens at',
    this.endLabel = 'Closes at',
    this.onLabel = 'Open',
    this.offLabel = 'Closed',
  });

  Future<String?> _pickTime(BuildContext context, String current) async {
    final minutes = DayHours.minutesOf(current);
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60),
      builder:
          (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
            child: child!,
          ),
    );
    if (picked == null) return null;
    String two(int value) => value.toString().padLeft(2, '0');
    return '${two(picked.hour)}:${two(picked.minute)}';
  }

  void _copyToAll(BuildContext context, String fromKey) {
    final source = hours.day(fromKey);
    onChanged(
      WeeklyHours({for (final key in WeeklyHours.dayKeys) key: source}),
    );
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          AppStrings.format(
            context,
            'Copied {day} to every day',
            values: {
              'day': AppStrings.translate(
                context,
                WeeklyHours.dayNames[fromKey]!,
              ),
            },
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final todayKey = WeeklyHours.keyOf(WeeklyHours.algeriaNow());
    return Column(
      children: [
        for (final key in WeeklyHours.dayKeys)
          _DayCard(
            name: AppStrings.translate(context, WeeklyHours.dayNames[key]!),
            isToday: key == todayKey,
            hours: hours.day(key),
            enabled: enabled,
            labels: (startLabel, endLabel, onLabel, offLabel),
            onChanged: (day) => onChanged(hours.withDay(key, day)),
            pickTime: (current) => _pickTime(context, current),
            onCopyToAll: () => _copyToAll(context, key),
          ),
      ],
    );
  }
}

class _DayCard extends StatelessWidget {
  final String name;
  final bool isToday;
  final DayHours hours;
  final bool enabled;
  final (String, String, String, String) labels;
  final ValueChanged<DayHours> onChanged;
  final Future<String?> Function(String current) pickTime;
  final VoidCallback onCopyToAll;

  const _DayCard({
    required this.name,
    required this.isToday,
    required this.hours,
    required this.enabled,
    required this.labels,
    required this.onChanged,
    required this.pickTime,
    required this.onCopyToAll,
  });

  @override
  Widget build(BuildContext context) {
    String tr(String text) => AppStrings.translate(context, text);
    final theme = Theme.of(context);
    final (startLabel, endLabel, onLabel, offLabel) = labels;

    Widget timeButton(String label, String value, ValueChanged<String> set) {
      return Expanded(
        child: OutlinedButton(
          onPressed:
              !enabled || hours.closed
                  ? null
                  : () async {
                    final picked = await pickTime(value);
                    if (picked != null) set(picked);
                  },
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(label, style: theme.textTheme.labelSmall),
              Directionality(
                textDirection: TextDirection.ltr,
                child: Text(value, style: theme.textTheme.titleMedium),
              ),
            ],
          ),
        ),
      );
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 8, 12),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    isToday ? '$name · ${tr('Today')}' : name,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Text(tr(hours.closed ? offLabel : onLabel)),
                Switch(
                  value: !hours.closed,
                  onChanged:
                      enabled
                          ? (open) => onChanged(hours.copyWith(closed: !open))
                          : null,
                ),
                PopupMenuButton<String>(
                  enabled: enabled,
                  onSelected: (_) => onCopyToAll(),
                  itemBuilder:
                      (_) => [
                        PopupMenuItem(
                          value: 'copy',
                          child: Text(tr('Copy to all days')),
                        ),
                      ],
                ),
              ],
            ),
            if (!hours.closed)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Row(
                  children: [
                    timeButton(
                      tr(startLabel),
                      hours.open,
                      (value) => onChanged(hours.copyWith(open: value)),
                    ),
                    const SizedBox(width: 12),
                    timeButton(
                      tr(endLabel),
                      hours.close,
                      (value) => onChanged(hours.copyWith(close: value)),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
