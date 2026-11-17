import 'package:flutter/material.dart';

import 'package:shared_utils/shared_utils.dart';

import 'legal_texts.dart';

enum LegalDocument { terms, privacy }

/// Terms of Service or Privacy Policy, in Arabic or English to match the app
/// language. The same text is published at /terms and /privacy.
class LegalScreen extends StatelessWidget {
  final LegalDocument document;

  const LegalScreen({super.key, required this.document});

  static Future<void> open(BuildContext context, LegalDocument document) {
    return Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => LegalScreen(document: document)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final arabic = Localizations.localeOf(context).languageCode == 'ar';
    final text = switch (document) {
      LegalDocument.terms => arabic ? termsAr : termsEn,
      LegalDocument.privacy => arabic ? privacyAr : privacyEn,
    };
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: Text(text.title)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          children: [
            Text(
              text.updated,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            Text(text.intro, style: theme.textTheme.bodyLarge),
            for (final section in text.sections) ...[
              const SizedBox(height: 20),
              Text(
                section.heading,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              SelectableText(section.body, style: theme.textTheme.bodyMedium),
            ],
          ],
        ),
      ),
    );
  }
}

/// "By continuing you agree to..." line with links, shown on sign-up.
class LegalConsentText extends StatelessWidget {
  const LegalConsentText({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final link = TextButton.styleFrom(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      minimumSize: const Size(0, 32),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    );
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          AppStrings.translate(context, 'By creating an account you accept the'),
          style: theme.textTheme.bodySmall,
        ),
        TextButton(
          style: link,
          onPressed: () => LegalScreen.open(context, LegalDocument.terms),
          child: Text(AppStrings.translate(context, 'Terms of Service')),
        ),
        Text(
          AppStrings.translate(context, 'and the'),
          style: theme.textTheme.bodySmall,
        ),
        TextButton(
          style: link,
          onPressed: () => LegalScreen.open(context, LegalDocument.privacy),
          child: Text(AppStrings.translate(context, 'Privacy Policy')),
        ),
      ],
    );
  }
}
