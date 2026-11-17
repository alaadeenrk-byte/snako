enum ShareAppTarget { customer, driver, restaurant }

enum ShareContentType { restaurant, dish, driver }

class ShareContentDestination {
  final ShareContentType type;
  final String restaurantId;
  final String? menuItemId;
  final String? driverId;

  const ShareContentDestination({
    required this.type,
    this.restaurantId = '',
    this.menuItemId,
    this.driverId,
  });
}

class ShareLinks {
  static const _customerHost = 'food-delivery-mvp-2026-customer.web.app';
  static const _driverHost = 'food-delivery-mvp-2026-driver.web.app';
  static const _restaurantHost = 'food-delivery-mvp-2026-restaurant.web.app';

  static Uri app(ShareAppTarget target, {String? referralCode}) {
    final host = switch (target) {
      ShareAppTarget.customer => _customerHost,
      ShareAppTarget.driver => _driverHost,
      ShareAppTarget.restaurant => _restaurantHost,
    };
    final code = referralCode?.trim();
    if (target == ShareAppTarget.customer || code == null || code.isEmpty) {
      return Uri.https(host, '/register');
    }
    return Uri.https(host, '/register', {'ref': code});
  }

  static Uri restaurant(String restaurantId) {
    _requireId(restaurantId, 'restaurantId');
    return Uri.https(_customerHost, '/share', {
      'type': 'restaurant',
      'restaurantId': restaurantId,
    });
  }

  static Uri dish({required String restaurantId, required String menuItemId}) {
    _requireId(restaurantId, 'restaurantId');
    _requireId(menuItemId, 'menuItemId');
    return Uri.https(_customerHost, '/share', {
      'type': 'dish',
      'restaurantId': restaurantId,
      'menuItemId': menuItemId,
    });
  }

  static Uri driver(String driverId) {
    _requireId(driverId, 'driverId');
    return Uri.https(_customerHost, '/share', {
      'type': 'driver',
      'driverId': driverId,
    });
  }

  static ShareContentDestination? contentDestination(Uri uri) {
    if (uri.path != '/share' && uri.path != '/share-view') return null;

    final parameters = uri.queryParameters;
    if (parameters['type'] == 'driver') {
      final driverId = parameters['driverId'];
      if (driverId == null || driverId.isEmpty) return null;
      return ShareContentDestination(
        type: ShareContentType.driver,
        driverId: driverId,
      );
    }

    final restaurantId = parameters['restaurantId'];
    if (restaurantId == null || restaurantId.isEmpty) return null;

    return switch (parameters['type']) {
      'restaurant' => ShareContentDestination(
        type: ShareContentType.restaurant,
        restaurantId: restaurantId,
      ),
      'dish'
          when parameters['menuItemId'] != null &&
              parameters['menuItemId']!.isNotEmpty =>
        ShareContentDestination(
          type: ShareContentType.dish,
          restaurantId: restaurantId,
          menuItemId: parameters['menuItemId'],
        ),
      _ => null,
    };
  }

  static void _requireId(String value, String name) {
    if (value.trim().isEmpty) {
      throw ArgumentError.value(value, name, 'must not be empty');
    }
  }
}
