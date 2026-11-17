import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_models/shared_models.dart';
import 'package:shared_utils/shared_utils.dart';
import 'package:shared_widgets/shared_widgets.dart';

import '../../providers/restaurant_provider.dart';

/// Weekly opening hours. With automatic opening on, Snako opens and closes
/// the store at these times (Algeria time) every day.
class OpeningHoursScreen extends StatefulWidget {
  const OpeningHoursScreen({super.key});

  @override
  State<OpeningHoursScreen> createState() => _OpeningHoursScreenState();
}

class _OpeningHoursScreenState extends State<OpeningHoursScreen> {
  late WeeklyHours _hours;
  late bool _enabled;
  bool _saving = false;

  String _tr(String text) => AppStrings.translate(context, text);

  @override
  void initState() {
    super.initState();
    final restaurant = context.read<RestaurantProvider>().restaurant;
    _hours = restaurant?.openingHours ?? WeeklyHours.standard();
    _enabled = restaurant?.scheduleEnabled ?? true;
    if (restaurant?.openingHours == null) _enabled = true;
  }

  Future<void> _save() async {
    if (_enabled &&
        WeeklyHours.dayKeys.every((key) => _hours.day(key).closed)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _tr('Open at least one day, or turn off automatic opening.'),
          ),
          backgroundColor: SnakoColors.harissa,
        ),
      );
      return;
    }
    setState(() => _saving = true);
    try {
      await context.read<RestaurantProvider>().saveOpeningHours(
        _hours,
        enabled: _enabled,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_tr('Opening hours saved')),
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

    return Scaffold(
      appBar: AppBar(title: Text(_tr('Opening hours'))),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: CustomButton(
            text: _tr('Save opening hours'),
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
            child: SwitchListTile(
              value: _enabled,
              onChanged: (value) => setState(() => _enabled = value),
              title: Text(_tr('Open and close automatically')),
              subtitle: Text(
                _tr(
                  'Snako opens your store at the opening time and closes it at the closing time, every day (Algeria time).',
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          WeeklyHoursEditor(
            hours: _hours,
            enabled: _enabled,
            onChanged: (hours) => setState(() => _hours = hours),
          ),
          const SizedBox(height: 8),
          Text(
            _tr(
              'A closing time earlier than the opening time runs past midnight, for example 18:00 to 02:00.',
            ),
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
