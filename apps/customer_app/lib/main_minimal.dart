import 'package:flutter/material.dart';
import 'package:shared_utils/shared_utils.dart';
import 'package:shared_widgets/shared_widgets.dart';

// Minimal version without Firebase to reduce memory usage
void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppLocaleSettings.initialize();

  // Skip Firebase initialization to save memory
  print('Running in minimal mode (Firebase disabled)');

  runApp(const MinimalFoodDeliveryApp());
}

class MinimalFoodDeliveryApp extends StatelessWidget {
  const MinimalFoodDeliveryApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Locale>(
      valueListenable: AppLocaleSettings.locale,
      builder:
          (context, locale, _) => MaterialApp(
            locale: locale,
            supportedLocales: AppLocaleSettings.supportedLocales,
            localizationsDelegates: AppLocaleSettings.localizationsDelegates,
            title: 'snako',
            debugShowCheckedModeBanner: false,
            theme: SnakoTheme.light(),
            darkTheme: SnakoTheme.dark(),
            themeMode: ThemeMode.system,
            home: LanguageSelectionScreen(
              homeBuilder: (_) => const MinimalHomeScreen(),
            ),
          ),
    );
  }
}

class MinimalHomeScreen extends StatelessWidget {
  const MinimalHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const SnakoLogo(width: 128, height: 40)),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SnakoLogo(width: 240, height: 74),
            SizedBox(height: 20),
            SizedBox(height: 10),
            Text(
              'Running in minimal mode',
              style: TextStyle(fontSize: 16, color: Colors.grey),
            ),
            SizedBox(height: 20),
            Text(
              'Memory optimized version',
              style: TextStyle(
                fontSize: 14,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
