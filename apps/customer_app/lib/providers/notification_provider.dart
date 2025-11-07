import 'package:flutter/material.dart';
import 'package:shared_models/shared_models.dart';
import '../services/notification_service.dart';

class NotificationProvider extends ChangeNotifier {
  bool _orderUpdates = true;
  bool _deliveryUpdates = true;
  
  bool _isLoading = false;
  String? _error;

  // Getters
  bool get orderUpdates => _orderUpdates;
  bool get deliveryUpdates => _deliveryUpdates;
  bool get isLoading => _isLoading;
  String? get error => _error;

  // Update notification preferences
  Future<void> updateNotificationPreferences({
    bool? orderUpdates,
    bool? deliveryUpdates,
  }) async {
    _setLoading(true);
    _clearError();

    try {
      // Update local state
      if (orderUpdates != null) _orderUpdates = orderUpdates;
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
      _orderUpdates = true;
      _deliveryUpdates = true;
      
      _setLoading(false);
      notifyListeners();
    } catch (e) {
      _setError(e.toString());
      _setLoading(false);
    }
  }

  // Send order update notification
  Future<void> sendOrderUpdateNotification({
    required String orderId,
    required String status,
    required String message,
  }) async {
    if (_orderUpdates) {
      await LocalNotificationService.sendOrderUpdateNotification(
        orderId: orderId,
        status: status,
        message: message,
      );
    }
  }

  // Send delivery update notification
  Future<void> sendDeliveryUpdateNotification({
    required String orderId,
    required String message,
  }) async {
    if (_deliveryUpdates) {
      await LocalNotificationService.sendOrderUpdateNotification(
        orderId: orderId,
        status: 'delivery',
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
