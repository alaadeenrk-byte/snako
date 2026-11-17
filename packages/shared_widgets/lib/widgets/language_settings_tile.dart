import 'package:flutter/material.dart';
import 'package:shared_utils/shared_utils.dart';

class LanguageSettingsTile extends StatelessWidget {
  const LanguageSettingsTile({super.key});

  @override
  Widget build(BuildContext context) {
    final languageCode = Localizations.localeOf(context).languageCode;
    return ListTile(
      leading: const Icon(Icons.language),
      title: Text(AppStrings.translate(context, 'Language')),
      subtitle: Text(languageCode == 'ar' ? 'العربية' : 'English'),
      trailing: const Icon(Icons.arrow_forward_ios),
      onTap: () => _chooseLanguage(context),
    );
  }

  Future<void> _chooseLanguage(BuildContext context) async {
    final selectedLanguage = await showModalBottomSheet<String>(
      context: context,
      builder:
          (context) => SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  title: const Text('العربية'),
                  trailing:
                      Localizations.localeOf(context).languageCode == 'ar'
                          ? const Icon(Icons.check)
                          : null,
                  onTap: () => Navigator.pop(context, 'ar'),
                ),
                ListTile(
                  title: const Text('English'),
                  trailing:
                      Localizations.localeOf(context).languageCode == 'en'
                          ? const Icon(Icons.check)
                          : null,
                  onTap: () => Navigator.pop(context, 'en'),
                ),
              ],
            ),
          ),
    );
    if (selectedLanguage == null) return;

    try {
      await AppLocaleSettings.setLanguage(selectedLanguage);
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
