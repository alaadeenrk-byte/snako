import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_utils/shared_utils.dart';

void main() {
  testWidgets('Arabic translations use right-to-left layout', (tester) async {
    late String translatedProfile;
    late String translatedLoading;
    late String formattedEmail;
    late String formattedAddress;
    late String formattedOrderCount;
    late String formattedPaymentDelete;
    late String translatedMenuManagement;
    late String formattedDriverAssignment;
    late String formattedOrderItem;
    late String translatedPickupAction;
    late String translatedPickedUpStatus;
    late String translatedEmailClientFallback;
    late String translatedApprovalStatus;
    late String translatedDahabiaComingSoon;
    late String translatedCibComingSoon;
    late String translatedComingSoon;
    late String translatedAvailableNow;
    late String translatedPaymentAvailability;
    late String translatedCashCollection;
    late String formattedPlaceOrder;
    late TextDirection direction;

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ar'),
        supportedLocales: AppLocaleSettings.supportedLocales,
        localizationsDelegates: AppLocaleSettings.localizationsDelegates,
        home: Builder(
          builder: (context) {
            translatedProfile = AppStrings.translate(context, 'Profile');
            translatedLoading = AppStrings.translate(
              context,
              'Loading profile...',
            );
            formattedEmail = AppStrings.format(
              context,
              'We\'ve sent a password reset link to {email}',
              values: {'email': 'user@example.com'},
            );
            formattedAddress = AppStrings.format(
              context,
              '{title} set as default address',
              values: {'title': 'المنزل'},
            );
            formattedOrderCount = AppStrings.format(
              context,
              'Are you sure you want to delete all {count} order(s)?',
              values: {'count': '3'},
            );
            formattedPaymentDelete = AppStrings.format(
              context,
              'Are you sure you want to delete this payment method?\n\n**** **** **** {last4}',
              values: {'last4': '1234'},
            );
            translatedMenuManagement = AppStrings.translate(
              context,
              'Menu Management',
            );
            formattedDriverAssignment = AppStrings.format(
              context,
              'Driver {name} assigned to order',
              values: {'name': 'Alex'},
            );
            formattedOrderItem = AppStrings.format(
              context,
              '• {name} x{quantity} - {price}',
              values: {'name': 'Burger', 'quantity': '2', 'price': '1250 DZD'},
            );
            translatedPickupAction = AppStrings.translate(
              context,
              'Mark Picked Up',
            );
            translatedPickedUpStatus = AppStrings.translate(
              context,
              Formatters.formatOrderStatus('pickedup'),
            );
            translatedEmailClientFallback = AppStrings.translate(
              context,
              'Could not open email client',
            );
            translatedApprovalStatus = AppStrings.translate(
              context,
              'Your driver account is awaiting approval',
            );
            translatedDahabiaComingSoon = AppStrings.translate(
              context,
              'Dahabiya card',
            );
            translatedCibComingSoon = AppStrings.translate(context, 'CIB card');
            translatedComingSoon = AppStrings.translate(
              context,
              'Coming soon',
            );
            translatedAvailableNow = AppStrings.translate(
              context,
              'Available now',
            );
            translatedPaymentAvailability = AppStrings.translate(
              context,
              'Online payments are not available yet. Pay cash on delivery for now.',
            );
            translatedCashCollection = AppStrings.translate(
              context,
              'Order confirmed! Payment will be collected on delivery.',
            );
            formattedPlaceOrder = AppStrings.format(
              context,
              'Place order · {amount}',
              values: {'amount': '1,250 DZD'},
            );
            direction = Directionality.of(context);
            return Text(translatedProfile);
          },
        ),
      ),
    );

    expect(translatedProfile, 'الملف الشخصي');
    expect(translatedLoading, 'جارٍ تحميل الملف الشخصي...');
    expect(
      formattedEmail,
      'أرسلنا رابط إعادة تعيين كلمة المرور إلى user@example.com',
    );
    expect(formattedAddress, 'تم تعيين المنزل كعنوان افتراضي');
    expect(formattedOrderCount, 'هل أنت متأكد من حذف جميع الطلبات وعددها 3؟');
    expect(
      formattedPaymentDelete,
      'هل أنت متأكد من حذف طريقة الدفع هذه؟\n\n**** **** **** 1234',
    );
    expect(translatedMenuManagement, 'إدارة القائمة');
    expect(formattedDriverAssignment, 'تم تعيين السائق Alex للطلب');
    expect(formattedOrderItem, '• Burger ×2 - 1250 DZD');
    expect(translatedPickupAction, 'تأكيد الاستلام');
    expect(translatedPickedUpStatus, 'تم الاستلام');
    expect(translatedEmailClientFallback, 'تعذر فتح تطبيق البريد الإلكتروني');
    expect(translatedApprovalStatus, 'حساب السائق الخاص بك بانتظار الموافقة');
    expect(translatedDahabiaComingSoon, 'بطاقة الذهبية');
    expect(translatedCibComingSoon, 'بطاقة CIB');
    expect(translatedComingSoon, 'قريبًا');
    expect(translatedAvailableNow, 'متاح الآن');
    expect(
      translatedPaymentAvailability,
      'الدفع الإلكتروني غير متاح حاليًا. يرجى الدفع نقدًا عند الاستلام.',
    );
    expect(
      translatedCashCollection,
      'تم تأكيد الطلب! سيتم تحصيل المبلغ عند التوصيل.',
    );
    expect(formattedPlaceOrder, 'تأكيد الطلب · 1,250 DZD');
    expect(direction, TextDirection.rtl);
  });

  group('Formatters', () {
    test('formats currency in DZD by default', () {
      expect(Formatters.formatCurrency(1250), contains('DZD'));
      expect(Formatters.formatPrice(1250), '1250\u00A0DZD');
    });
  });

  group('ShareLinks', () {
    test('targets the deployed Firebase Hosting registration pages', () {
      expect(
        ShareLinks.app(ShareAppTarget.customer).toString(),
        'https://food-delivery-mvp-2026-customer.web.app/register',
      );
      expect(
        ShareLinks.app(ShareAppTarget.driver).host,
        'food-delivery-mvp-2026-driver.web.app',
      );
      expect(
        ShareLinks.app(ShareAppTarget.restaurant).host,
        'food-delivery-mvp-2026-restaurant.web.app',
      );
    });

    test('affiliate codes apply only to driver and restaurant app links', () {
      final driverLink = ShareLinks.app(
        ShareAppTarget.driver,
        referralCode: 'affiliate-1',
      );
      final restaurantLink = ShareLinks.app(
        ShareAppTarget.restaurant,
        referralCode: 'affiliate-1',
      );
      final customerLink = ShareLinks.app(
        ShareAppTarget.customer,
        referralCode: 'affiliate-1',
      );

      expect(driverLink.queryParameters, {'ref': 'affiliate-1'});
      expect(restaurantLink.queryParameters, {'ref': 'affiliate-1'});
      expect(customerLink.queryParameters, isEmpty);
    });

    test('encodes restaurant and dish identifiers as share parameters', () {
      final restaurantLink = ShareLinks.restaurant('restaurant-1');
      final dishLink = ShareLinks.dish(
        restaurantId: 'restaurant-1',
        menuItemId: 'dish-2',
      );
      final driverLink = ShareLinks.driver('driver-1');

      expect(restaurantLink.host, 'food-delivery-mvp-2026-customer.web.app');
      expect(restaurantLink.queryParameters, {
        'type': 'restaurant',
        'restaurantId': 'restaurant-1',
      });
      expect(dishLink.queryParameters, {
        'type': 'dish',
        'restaurantId': 'restaurant-1',
        'menuItemId': 'dish-2',
      });
      expect(driverLink.queryParameters, {
        'type': 'driver',
        'driverId': 'driver-1',
      });
    });

    test('parses valid restaurant, dish and driver share links', () {
      final restaurant = ShareLinks.contentDestination(
        ShareLinks.restaurant('restaurant-1'),
      );
      final dish = ShareLinks.contentDestination(
        ShareLinks.dish(restaurantId: 'restaurant-1', menuItemId: 'dish-2'),
      );
      final driver = ShareLinks.contentDestination(
        ShareLinks.driver('driver-1'),
      );

      expect(restaurant?.type, ShareContentType.restaurant);
      expect(restaurant?.restaurantId, 'restaurant-1');
      expect(dish?.type, ShareContentType.dish);
      expect(dish?.restaurantId, 'restaurant-1');
      expect(dish?.menuItemId, 'dish-2');
      expect(driver?.type, ShareContentType.driver);
      expect(driver?.driverId, 'driver-1');
      expect(
        ShareLinks.contentDestination(
          Uri.parse('https://example.com/share?type=dish&restaurantId=r'),
        ),
        isNull,
      );
      final landingUri = Uri.parse(
        'https://food-delivery-mvp-2026-customer.web.app/share-view'
        '?type=driver&driverId=driver-1',
      );
      expect(ShareLinks.contentDestination(landingUri)?.driverId, 'driver-1');
    });

    test('rejects empty restaurant or dish identifiers', () {
      expect(() => ShareLinks.restaurant(' '), throwsArgumentError);
      expect(() => ShareLinks.driver(' '), throwsArgumentError);
      expect(
        () => ShareLinks.dish(restaurantId: 'restaurant-1', menuItemId: ''),
        throwsArgumentError,
      );
    });
  });

  group('Formatters', () {
    test('formats distances in meters or kilometers', () {
      expect(Formatters.formatDistance(250), '250m');
      expect(Formatters.formatDistance(1500), '1.5km');
    });

    test('formats durations in hours and minutes', () {
      expect(Formatters.formatDuration(45), '45m');
      expect(Formatters.formatDuration(60), '1h');
      expect(Formatters.formatDuration(90), '1h 30m');
    });
  });

  group('Validators', () {
    test('validates email addresses', () {
      expect(Validators.validateEmail('user@example.com'), isNull);
      expect(Validators.validateEmail('invalid'), isNotNull);
    });

    test('validates required names', () {
      expect(Validators.validateName('Alex'), isNull);
      expect(Validators.validateName(''), 'Name is required');
    });
  });
}
