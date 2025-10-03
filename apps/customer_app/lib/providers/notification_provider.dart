import 'package:flutter/material.dart';
import 'package:shared_models/shared_models.dart';
import '../services/notification_service.dart';

class NotificationProvider extends ChangeNotifier {
  bool _pushNotifications = true;
  bool _emailNotifications = true;
  bool _smsNotifications = false;
  bool _orderUpdates = true;
  bool _promotions = true;
  bool _restaurantUpdates = true;
  bool _deliveryUpdates = true;
  
  bool _isLoading = false;
  String? _error;

  // Getters
  bool get pushNotifications => _pushNotifications;
  bool get emailNotifications => _emailNotifications;
  bool get smsNotifications => _smsNotifications;
  bool get orderUpdates => _orderUpdates;
  bool get promotions => _promotions;
  bool get restaurantUpdates => _restaurantUpdates;
  bool get deliveryUpdates => _deliveryUpdates;
  bool get isLoading => _isLoading;
  String? get error => _error;

  // Update notification preferences
  Future<void> updateNotificationPreferences({
    bool? pushNotifications,
    bool? emailNotifications,
    bool? smsNotifications,
    bool? orderUpdates,
    bool? promotions,
    bool? restaurantUpdates,
    bool? deliveryUpdates,
  }) async {
    _setLoading(true);
    _clearError();

    try {
      // Update local state
      if (pushNotifications != null) _pushNotifications = pushNotifications;
      if (emailNotifications != null) _emailNotifications = emailNotifications;
      if (smsNotifications != null) _smsNotifications = smsNotifications;
      if (orderUpdates != null) _orderUpdates = orderUpdates;
      if (promotions != null) _promotions = promotions;
      if (restaurantUpdates != null) _restaurantUpdates = restaurantUpdates;
      if (deliveryUpdates != null) _deliveryUpdates = deliveryUpdates;

      // In a real app, you would save these preferences to Firestore
      // await _firestoreService.updateNotificationPreferences(userId, preferences);
      
      _setLoading(false);
      notifyListeners();
    } catch (e) {
      _setError(e.toString());
      _setLoading(false);
    }
  }

  // Load notification preferences from storage
  Future<void> loadNotificationPreferences(String userId) async {
    _setLoading(true);
    _clearError();

    try {
      // In a real app, you would load from Firestore
      // final preferences = await _firestoreService.getNotificationPreferences(userId);
      
      // For now, use default values
      _pushNotifications = true;
      _emailNotifications = true;
      _smsNotifications = false;
      _orderUpdates = true;
      _promotions = true;
      _restaurantUpdates = true;
      _deliveryUpdates = true;
      
      _setLoading(false);
      notifyListeners();
    } catch (e) {
      _setError(e.toString());
      _setLoading(false);
    }
  }

  // Send test notification
  Future<void> sendTestNotification() async {
    if (_pushNotifications) {
      await LocalNotificationService.sendTestNotification();
    }
  }

  // Send promotion notification
  Future<void> sendPromotionNotification({
    required String title,
    required String message,
  }) async {
    if (_pushNotifications && _promotions) {
      await LocalNotificationService.sendPromotionNotification(
        title: title,
        message: message,
      );
    }
  }

  void _setLoading(bool loading) {
    _isLoading = loading;
    notifyListeners();
  }

  void _setError(String error) {
    _error = error;
    notifyListeners();
  }

  void _clearError() {
    _error = null;
    notifyListeners();
  }
}
