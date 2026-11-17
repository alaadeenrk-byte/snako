import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_models/shared_models.dart';

void main() {
  test('restaurant defaults to the configured delivery fee', () {
    final now = DateTime(2026);
    final restaurant = Restaurant(
      id: 'restaurant-1',
      name: 'Test Restaurant',
      description: '',
      address: '',
      phone: '',
      email: '',
      location: const GeoPoint(46.0725, 18.2308),
      ownerId: 'owner-1',
      createdAt: now,
      updatedAt: now,
    );

    expect(restaurant.deliveryFee, 500.0);
  });
}
