import 'package:shared_models/shared_models.dart';

class DynamicDeliveryCalculationService {
  /// Calculate total delivery fee for an order based on individual menu item delivery fees
  static double calculateTotalDeliveryFee(List<OrderItem> orderItems) {
    if (orderItems.isEmpty) return 0.0;
    
    // Group items by restaurant
    final Map<String, List<OrderItem>> restaurantGroups = {};
    for (final item in orderItems) {
      if (!restaurantGroups.containsKey(item.restaurantId)) {
        restaurantGroups[item.restaurantId] = [];
      }
      restaurantGroups[item.restaurantId]!.add(item);
    }
    
    double totalDeliveryFee = 0.0;
    
    // Calculate delivery fee for each restaurant
    for (final restaurantItems in restaurantGroups.values) {
      totalDeliveryFee += _calculateRestaurantDeliveryFee(restaurantItems);
    }
    
    return totalDeliveryFee;
  }
  
  /// Calculate delivery fee for items from a single restaurant
  static double _calculateRestaurantDeliveryFee(List<OrderItem> restaurantItems) {
    if (restaurantItems.isEmpty) return 0.0;
    
    // Find the highest delivery fee among all items from this restaurant
    double maxDeliveryFee = 0.0;
    
    for (final item in restaurantItems) {
      if (item.deliveryFee > maxDeliveryFee) {
        maxDeliveryFee = item.deliveryFee;
      }
    }
    
    return maxDeliveryFee;
  }
  
  /// Calculate delivery fee breakdown for display
  static Map<String, double> calculateDeliveryFeeBreakdown(List<OrderItem> orderItems) {
    if (orderItems.isEmpty) return {};
    
    // Group items by restaurant
    final Map<String, List<OrderItem>> restaurantGroups = {};
    for (final item in orderItems) {
      if (!restaurantGroups.containsKey(item.restaurantId)) {
        restaurantGroups[item.restaurantId] = [];
      }
      restaurantGroups[item.restaurantId]!.add(item);
    }
    
    final Map<String, double> breakdown = {};
    
    // Calculate delivery fee for each restaurant
    for (final entry in restaurantGroups.entries) {
      final restaurantId = entry.key;
      final restaurantItems = entry.value;
      
      final deliveryFee = _calculateRestaurantDeliveryFee(restaurantItems);
      if (deliveryFee > 0) {
        breakdown[restaurantId] = deliveryFee;
      }
    }
    
    return breakdown;
  }
  
  /// Get delivery fee explanation for customer
  static String getDeliveryFeeExplanation(List<OrderItem> orderItems) {
    if (orderItems.isEmpty) return 'No items in cart';
    
    final breakdown = calculateDeliveryFeeBreakdown(orderItems);
    
    if (breakdown.isEmpty) {
      return 'Free delivery for all items';
    }
    
    if (breakdown.length == 1) {
      final fee = breakdown.values.first;
      return fee == 0 ? 'Free delivery' : 'Delivery fee: ${fee.toStringAsFixed(0)} HUF';
    }
    
    // Multiple restaurants
    final totalFee = breakdown.values.fold(0.0, (sum, fee) => sum + fee);
    return 'Delivery fee: ${totalFee.toStringAsFixed(0)} HUF (from ${breakdown.length} restaurants)';
  }
  
  /// Check if order qualifies for free delivery
  static bool isFreeDelivery(List<OrderItem> orderItems) {
    return calculateTotalDeliveryFee(orderItems) == 0.0;
  }
  
  /// Get minimum order amount for free delivery (if applicable)
  static double getMinimumOrderForFreeDelivery(List<OrderItem> orderItems) {
    // This could be configured per restaurant or globally
    // For now, return a default value
    return 2000.0; // 2000 HUF minimum for free delivery
  }
  
  /// Calculate total order value including delivery fees
  static double calculateTotalOrderValue(List<OrderItem> orderItems) {
    final subtotal = orderItems.fold(0.0, (sum, item) => sum + item.totalPrice);
    final deliveryFee = calculateTotalDeliveryFee(orderItems);
    return subtotal + deliveryFee;
  }
  
  /// Get delivery fee summary for order confirmation
  static Map<String, dynamic> getDeliveryFeeSummary(List<OrderItem> orderItems) {
    final totalDeliveryFee = calculateTotalDeliveryFee(orderItems);
    final breakdown = calculateDeliveryFeeBreakdown(orderItems);
    final isFree = isFreeDelivery(orderItems);
    
    return {
      'totalDeliveryFee': totalDeliveryFee,
      'isFreeDelivery': isFree,
      'breakdown': breakdown,
      'explanation': getDeliveryFeeExplanation(orderItems),
      'restaurantCount': breakdown.length,
    };
  }
  
  /// Validate delivery fee configuration
  static List<String> validateDeliveryFeeConfiguration(List<OrderItem> orderItems) {
    final List<String> issues = [];
    
    for (final item in orderItems) {
      if (item.deliveryFee < 0) {
        issues.add('${item.name}: Delivery fee cannot be negative');
      }
      
      if (item.deliveryFee > item.price * 0.5) {
        issues.add('${item.name}: Delivery fee is very high (${item.deliveryFee} HUF for ${item.price} HUF item)');
      }
    }
    
    return issues;
  }
  
  /// Get delivery fee recommendations for restaurant
  static Map<String, dynamic> getDeliveryFeeRecommendations(List<MenuItem> menuItems) {
    final Map<String, List<double>> categoryFees = {};
    
    // Group delivery fees by category
    for (final item in menuItems) {
      for (final category in item.categories) {
        if (!categoryFees.containsKey(category)) {
          categoryFees[category] = [];
        }
        categoryFees[category]!.add(item.deliveryFee);
      }
    }
    
    final Map<String, dynamic> recommendations = {};
    
    for (final entry in categoryFees.entries) {
      final category = entry.key;
      final fees = entry.value;
      
      if (fees.isNotEmpty) {
        final avgFee = fees.reduce((a, b) => a + b) / fees.length;
        final maxFee = fees.reduce((a, b) => a > b ? a : b);
        final minFee = fees.reduce((a, b) => a < b ? a : b);
        
        recommendations[category] = {
          'average': avgFee,
          'maximum': maxFee,
          'minimum': minFee,
          'count': fees.length,
          'recommendation': _getFeeRecommendation(avgFee),
        };
      }
    }
    
    return recommendations;
  }
  
  static String _getFeeRecommendation(double avgFee) {
    if (avgFee == 0) {
      return 'Free delivery - good for customer attraction';
    } else if (avgFee < 200) {
      return 'Low delivery fee - competitive pricing';
    } else if (avgFee < 500) {
      return 'Moderate delivery fee - balanced approach';
    } else {
      return 'High delivery fee - consider reducing for better competitiveness';
    }
  }
}








