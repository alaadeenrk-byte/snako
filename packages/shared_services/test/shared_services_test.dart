import 'package:flutter_test/flutter_test.dart';
import 'package:shared_services/services/stripe_payment_service.dart';

void main() {
  test('Stripe service exposes its mock test cards in test mode', () {
    expect(StripePaymentService.isTestMode(), isTrue);

    final testCards = StripePaymentService.getTestCards();

    expect(testCards, hasLength(5));
    expect(
      testCards.map((card) => card.number),
      containsAll(['4242424242424242', '4000000000000002', '4000000000009995']),
    );
  });
}
