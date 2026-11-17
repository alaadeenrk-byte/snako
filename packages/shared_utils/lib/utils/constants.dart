class AppConstants {
  // App Information
  static const String appName = 'snako';
  static const String appVersion = '1.0.0';
  
  // API Keys (These should be moved to environment variables in production)
  static const String googleMapsApiKey = 'YOUR_GOOGLE_MAPS_API_KEY';
  
  // Firebase Collections
  static const String usersCollection = 'users';
  static const String restaurantsCollection = 'restaurants';
  static const String menuItemsCollection = 'menuItems';
  static const String ordersCollection = 'orders';
  static const String driversCollection = 'drivers';
  static const String reviewsCollection = 'reviews';
  
  // Order Status
  static const String orderStatusPending = 'pending';
  static const String orderStatusConfirmed = 'confirmed';
  static const String orderStatusPreparing = 'preparing';
  static const String orderStatusReady = 'ready';
  static const String orderStatusPickedUp = 'pickedUp';
  static const String orderStatusDelivered = 'delivered';
  static const String orderStatusCancelled = 'cancelled';
  
  // Payment Status
  static const String paymentStatusPending = 'pending';
  static const String paymentStatusPaid = 'paid';
  static const String paymentStatusFailed = 'failed';
  static const String paymentStatusRefunded = 'refunded';
  
  // User Types
  static const String userTypeCustomer = 'customer';
  static const String userTypeRestaurant = 'restaurant';
  static const String userTypeDriver = 'driver';
  
  // Driver Status
  static const String driverStatusOffline = 'offline';
  static const String driverStatusAvailable = 'available';
  static const String driverStatusBusy = 'busy';
  static const String driverStatusOnDelivery = 'onDelivery';
  
  // Notification Topics
  static const String topicNewOrders = 'new_orders';
  static const String topicOrderUpdates = 'order_updates';
  static const String topicDriverUpdates = 'driver_updates';
  
  // Default Values
  static const double defaultDeliveryRadius = 10.0; // km
  static const double defaultDeliveryFee = 500.0;
  // Snako charges no tax on orders.
  static const double defaultTaxRate = 0;
  static const int defaultEstimatedDeliveryTime = 30; // minutes
  
  // UI Constants
  static const double defaultPadding = 16.0;
  static const double defaultBorderRadius = 8.0;
  static const double defaultElevation = 2.0;
  
  // Animation Durations
  static const Duration shortAnimation = Duration(milliseconds: 200);
  static const Duration mediumAnimation = Duration(milliseconds: 300);
  static const Duration longAnimation = Duration(milliseconds: 500);
  
  // Validation
  static const int minPasswordLength = 6;
  static const int maxNameLength = 50;
  static const int maxDescriptionLength = 500;
  static const int maxPhoneLength = 15;
  
  // File Upload
  static const int maxImageSize = 5 * 1024 * 1024; // 5MB
  static const List<String> allowedImageTypes = ['jpg', 'jpeg', 'png', 'webp'];
  
  // Pagination
  static const int defaultPageSize = 20;
  static const int maxPageSize = 100;
}



