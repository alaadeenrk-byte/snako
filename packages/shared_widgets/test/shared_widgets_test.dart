import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_utils/shared_utils.dart';
import 'package:shared_widgets/shared_widgets.dart';

void main() {
  test('Snako themes use the identity palette and typography', () {
    final lightTheme = SnakoTheme.light();
    final darkTheme = SnakoTheme.dark();

    expect(lightTheme.colorScheme.primary, SnakoColors.harissaText);
    expect(lightTheme.colorScheme.secondary, SnakoColors.semoule);
    expect(lightTheme.colorScheme.surface, SnakoColors.creme);
    expect(lightTheme.textTheme.bodyLarge?.fontFamily, 'Cairo');
    expect(lightTheme.textTheme.headlineLarge?.fontFamily, 'Fraunces');
    expect(darkTheme.colorScheme.primary, SnakoColors.semoule);
    expect(darkTheme.colorScheme.surface, SnakoColors.cafeNoir);
    expect(darkTheme.colorScheme.onSurface, SnakoColors.creme);
  });

  testWidgets('SnakoLogo loads a variant suited to the active theme', (
    tester,
  ) async {
    for (final brightness in Brightness.values) {
      final theme =
          brightness == Brightness.dark
              ? SnakoTheme.dark()
              : SnakoTheme.light();

      await tester.pumpWidget(
        MaterialApp(theme: theme, home: const Scaffold(body: SnakoLogo())),
      );
      await tester.pumpAndSettle();

      final image = tester.widget<Image>(find.byType(Image));
      expect(
        image.image,
        isA<AssetImage>().having(
          (asset) => asset.assetName,
          'assetName',
          brightness == Brightness.dark
              ? 'packages/shared_widgets/assets/brand/snako-bilingual-reverse-noir.png'
              : 'packages/shared_widgets/assets/brand/snako-bilingual-positive.png',
        ),
      );
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('LoadingWidget displays its message', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: LoadingWidget(message: 'Loading orders...')),
    );

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('Loading orders...'), findsOneWidget);
  });

  testWidgets('LoadingWidget translates messages into Arabic', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ar'),
        supportedLocales: AppLocaleSettings.supportedLocales,
        localizationsDelegates: AppLocaleSettings.localizationsDelegates,
        home: const LoadingWidget(message: 'Loading orders...'),
      ),
    );

    expect(find.text('جارٍ تحميل الطلبات...'), findsOneWidget);
  });

  testWidgets('CustomErrorWidget displays a retry action', (tester) async {
    var retried = false;

    await tester.pumpWidget(
      MaterialApp(
        home: CustomErrorWidget(
          message: 'Could not load orders',
          onRetry: () => retried = true,
        ),
      ),
    );

    expect(find.text('Could not load orders'), findsOneWidget);
    await tester.tap(find.text('Try Again'));

    expect(retried, isTrue);
  });

  testWidgets('CustomErrorWidget translates its actions into Arabic', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ar'),
        supportedLocales: AppLocaleSettings.supportedLocales,
        localizationsDelegates: AppLocaleSettings.localizationsDelegates,
        home: CustomErrorWidget(message: 'تعذر تحميل البيانات', onRetry: () {}),
      ),
    );

    expect(find.text('عذرًا! حدث خطأ ما'), findsOneWidget);
    expect(find.text('حاول مرة أخرى'), findsOneWidget);
  });
}
