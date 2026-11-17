import 'package:flutter/material.dart';
import 'package:shared_utils/shared_utils.dart';

class LanguageSelectionScreen extends StatefulWidget {
  const LanguageSelectionScreen({required this.homeBuilder, super.key});

  final WidgetBuilder homeBuilder;

  @override
  State<LanguageSelectionScreen> createState() =>
      _LanguageSelectionScreenState();
}

class _LanguageSelectionScreenState extends State<LanguageSelectionScreen> {
  late bool _showPicker = AppLocaleSettings.needsSelection;

  @override
  Widget build(BuildContext context) {
    if (!_showPicker) return widget.homeBuilder(context);

    return Scaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.language, size: 56),
                const SizedBox(height: 24),
                Text(
                  AppStrings.translate(context, 'Choose your language'),
                  style: Theme.of(context).textTheme.headlineSmall,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  AppStrings.translate(
                    context,
                    'Select the language you want to use in the app.',
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () => _selectLanguage(context, 'ar'),
                    child: const Text('العربية'),
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: () => _selectLanguage(context, 'en'),
                    child: const Text('English'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _selectLanguage(
    BuildContext context,
    String languageCode,
  ) async {
    try {
      await AppLocaleSettings.setLanguage(languageCode);
      if (mounted) setState(() => _showPicker = false);
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppStrings.format(
                context,
                'Could not save language preference: {error}',
                values: {'error': error.toString()},
              ),
            ),
          ),
        );
      }
    }
  }
}
