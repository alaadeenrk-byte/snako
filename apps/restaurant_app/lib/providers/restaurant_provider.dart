import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:shared_services/shared_services.dart';
import 'package:shared_models/shared_models.dart';

class RestaurantProvider extends ChangeNotifier {
  final FirestoreService _firestoreService = FirestoreService();

  Restaurant? _restaurant;
  bool _isLoading = false;
  String? _error;

  Restaurant? get restaurant => _restaurant;
  bool get isLoading => _isLoading;
  String? get error => _error;

  Future<void> loadRestaurant(String restaurantId) async {
    try {
      _isLoading = true;
      _error = null;
      notifyListeners();

      var restaurant = await _firestoreService.getRestaurant(restaurantId);
      // Restaurants cannot write their document before approval, so the first
      // load after approval creates it from the sign-up details.
      restaurant ??= await _createRestaurantFromProfile(restaurantId);
      _restaurant = restaurant;
      _isLoading = false;
      notifyListeners();
      _watch(restaurantId);
    } catch (e) {
      _error = e.toString();
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<Restaurant?> _createRestaurantFromProfile(String restaurantId) async {
    final db = FirebaseFirestore.instance;
    final profile =
        (await db.collection('users').doc(restaurantId).get()).data();
    if (profile == null ||
        profile['userType'] != 'restaurant' ||
        profile['isApproved'] != true) {
      return null;
    }

    final now = DateTime.now();
    final restaurant = Restaurant(
      id: restaurantId,
      name: profile['name'] as String? ?? '',
      description: '',
      address: '',
      phone: profile['phone'] as String? ?? '',
      email: profile['email'] as String? ?? '',
      deliveryFee: 500.0,
      location: const GeoPoint(0, 0),
      ownerId: restaurantId,
      isOpen: false,
      createdAt: now,
      updatedAt: now,
    );
    await db
        .collection('restaurants')
        .doc(restaurantId)
        .set(restaurant.toFirestore());
    return restaurant;
  }

  Future<void> updateRestaurant(Restaurant restaurant) async {
    try {
      _isLoading = true;
      _error = null;
      notifyListeners();

      await _firestoreService.updateRestaurant(restaurant);
      _restaurant = restaurant;
      _isLoading = false;
      notifyListeners();
    } catch (e) {
      _error = e.toString();
      _isLoading = false;
      notifyListeners();
    }
  }

  /// The manual open/closed switch. Closing is an emergency closure that
  /// overrides the weekly schedule until the store reopens.
  Future<void> updateRestaurantStatus(bool isOpen) =>
      setEmergencyClosed(!isOpen);

  /// Closes the store now whatever its schedule says, or lifts that closure.
  /// On reopening, a store with a schedule follows it again.
  Future<void> setEmergencyClosed(bool closed) async {
    final current = _restaurant;
    if (current == null) return;
    final open = !closed && _scheduleSaysOpen(current);
    await _write(current.id, {'emergencyClosed': closed, 'isOpen': open});
    _restaurant = current.copyWith(emergencyClosed: closed, isOpen: open);
    notifyListeners();
  }

  /// Saves the weekly hours. With [enabled], Snako opens and closes the store
  /// automatically from now on.
  Future<void> saveOpeningHours(
    WeeklyHours hours, {
    required bool enabled,
  }) async {
    final current = _restaurant;
    if (current == null) return;
    final updated = current.copyWith(
      openingHours: hours,
      scheduleEnabled: enabled,
    );
    final open = !updated.emergencyClosed && _scheduleSaysOpen(updated);
    await _write(current.id, {
      'openingHours': hours.toMap(),
      'scheduleEnabled': enabled,
      'isOpen': open,
    });
    _restaurant = updated.copyWith(isOpen: open);
    notifyListeners();
  }

  bool _scheduleSaysOpen(Restaurant restaurant) {
    final hours = restaurant.openingHours;
    if (!restaurant.scheduleEnabled || hours == null) return true;
    return hours.isOpenAt(WeeklyHours.algeriaNow());
  }

  Future<void> _write(String id, Map<String, dynamic> fields) async {
    try {
      _error = null;
      await FirebaseFirestore.instance
          .collection('restaurants')
          .doc(id)
          .update({
            ...fields,
            'openStateChangedBy': 'store',
            'openStateChangedAt': FieldValue.serverTimestamp(),
            'updatedAt': Timestamp.now(),
          });
    } catch (e) {
      _error = e.toString();
      notifyListeners();
      rethrow;
    }
  }

  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _subscription;

  /// Keeps the store in sync when the schedule opens or closes it.
  void _watch(String restaurantId) {
    _subscription?.cancel();
    _subscription = FirebaseFirestore.instance
        .collection('restaurants')
        .doc(restaurantId)
        .snapshots()
        .listen((snapshot) {
          if (!snapshot.exists) return;
          try {
            _restaurant = Restaurant.fromFirestore(snapshot);
          } catch (_) {
            return; // incomplete store record: keep the last good one
          }
          notifyListeners();
        }, onError: (_) {});
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  void clearError() {
    _error = null;
    notifyListeners();
  }
}
