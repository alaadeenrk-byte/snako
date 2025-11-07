/// Enums for the food delivery platform
enum UserType {
  customer,
  restaurant,
  driver,
  admin,
}

enum OrderStatus {
  pending,
  confirmed,
  preparing,
  ready,
  pickedUp,
  delivered,
  cancelled,
  refunded,
}

enum PaymentStatus {
  pending,
  processing,
  completed,
  failed,
  refunded,
}

enum PaymentMethod {
  card,
  cash,
  wallet,
  bankTransfer,
}

enum DriverStatus {
  available,
  busy,
  offline,
  onBreak,
}

enum RestaurantStatus {
  open,
  closed,
  busy,
  maintenance,
}

enum OrderType {
  delivery,
  pickup,
  dineIn,
}

enum NotificationType {
  orderUpdate,
  driverAssignment,
  deliveryComplete,
  cancellation,
  payment,
  promotion,
}

enum AnalyticsEvent {
  orderCreated,
  orderCompleted,
  orderCancelled,
  driverAssigned,
  deliveryCompleted,
  paymentProcessed,
  userRegistered,
  restaurantAdded,
}








