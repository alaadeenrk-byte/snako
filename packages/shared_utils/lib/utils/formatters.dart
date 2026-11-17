import 'package:intl/intl.dart';

class Formatters {
  /// The Algerian dinar symbol: a private-use character drawn by the
  /// SnakoCurrency font (shared_widgets), which the Snako theme adds to every
  /// text style. Only use it in text the app itself draws, never in text
  /// handed to the phone (system notifications, sharing), which cannot draw it.
  static const String dinarSymbol = '\uE901';

  /// What follows an amount. "DZD" by default; the customer app sets it to
  /// [dinarSymbol] at start-up.
  static String currencySymbol = 'DZD';

  // Same style everywhere in an app: "1600 DZD", or "1600" + the symbol.
  static String formatCurrency(double amount, {String? symbol}) {
    return '${amount.toStringAsFixed(0)}\u00A0${symbol ?? currencySymbol}';
  }

  // Algerian dinar formatter
  static String formatPrice(double amount) => formatCurrency(amount);

  // Date formatter
  static String formatDate(DateTime date, {String pattern = 'MMM dd, yyyy'}) {
    final formatter = DateFormat(pattern);
    return formatter.format(date);
  }

  // Time formatter
  static String formatTime(DateTime time, {String pattern = 'HH:mm'}) {
    final formatter = DateFormat(pattern);
    return formatter.format(time);
  }

  // DateTime formatter
  static String formatDateTime(DateTime dateTime, {String pattern = 'MMM dd, yyyy HH:mm'}) {
    final formatter = DateFormat(pattern);
    return formatter.format(dateTime);
  }

  // Phone number formatter
  static String formatPhoneNumber(String phone) {
    // Remove all non-digit characters
    final digits = phone.replaceAll(RegExp(r'[^\d]'), '');
    
    if (digits.length == 10) {
      return '(${digits.substring(0, 3)}) ${digits.substring(3, 6)}-${digits.substring(6)}';
    } else if (digits.length == 11 && digits.startsWith('1')) {
      return '+1 (${digits.substring(1, 4)}) ${digits.substring(4, 7)}-${digits.substring(7)}';
    }
    
    return phone; // Return original if format is not recognized
  }

  // Distance formatter
  static String formatDistance(double distanceInMeters) {
    if (distanceInMeters < 1000) {
      return '${distanceInMeters.round()}m';
    } else {
      final km = distanceInMeters / 1000;
      return '${km.toStringAsFixed(1)}km';
    }
  }

  // Duration formatter
  static String formatDuration(int minutes) {
    if (minutes < 60) {
      return '${minutes}m';
    } else {
      final hours = minutes ~/ 60;
      final remainingMinutes = minutes % 60;
      if (remainingMinutes == 0) {
        return '${hours}h';
      } else {
        return '${hours}h ${remainingMinutes}m';
      }
    }
  }

  // Rating formatter
  static String formatRating(double rating) {
    return rating.toStringAsFixed(1);
  }

  // Order status formatter
  static String formatOrderStatus(String status) {
    switch (status.toLowerCase()) {
      case 'pending':
        return 'Pending';
      case 'confirmed':
        return 'Confirmed';
      case 'preparing':
        return 'Preparing';
      case 'ready':
        return 'Ready';
      case 'pickedup':
        return 'Picked Up';
      case 'delivered':
        return 'Delivered';
      case 'cancelled':
        return 'Cancelled';
      default:
        return status;
    }
  }

  // Payment status formatter
  static String formatPaymentStatus(String status) {
    switch (status.toLowerCase()) {
      case 'pending':
        return 'Pending';
      case 'paid':
        return 'Paid';
      case 'failed':
        return 'Failed';
      case 'refunded':
        return 'Refunded';
      default:
        return status;
    }
  }

  // Driver status formatter
  static String formatDriverStatus(String status) {
    switch (status.toLowerCase()) {
      case 'offline':
        return 'Offline';
      case 'available':
        return 'Available';
      case 'busy':
        return 'Busy';
      case 'ondelivery':
        return 'On Delivery';
      default:
        return status;
    }
  }

  // File size formatter
  static String formatFileSize(int bytes) {
    if (bytes < 1024) {
      return '${bytes}B';
    } else if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(1)}KB';
    } else if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)}MB';
    } else {
      return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(1)}GB';
    }
  }

  // Credit card formatter
  static String formatCreditCard(String cardNumber) {
    // Remove all non-digit characters
    final digits = cardNumber.replaceAll(RegExp(r'[^\d]'), '');
    
    // Add spaces every 4 digits
    final formatted = digits.replaceAllMapped(
      RegExp(r'.{4}'),
      (match) => '${match.group(0)} ',
    ).trim();
    
    return formatted;
  }

  // Expiry date formatter
  static String formatExpiryDate(String expiry) {
    // Remove all non-digit characters
    final digits = expiry.replaceAll(RegExp(r'[^\d]'), '');
    
    if (digits.length >= 2) {
      final month = digits.substring(0, 2);
      final year = digits.length >= 4 ? digits.substring(2, 4) : '';
      return '$month/$year';
    }
    
    return expiry;
  }

  // Relative time formatter
  static String formatRelativeTime(DateTime dateTime) {
    final now = DateTime.now();
    final difference = now.difference(dateTime);
    
    if (difference.inDays > 7) {
      return formatDate(dateTime);
    } else if (difference.inDays > 0) {
      return '${difference.inDays}d ago';
    } else if (difference.inHours > 0) {
      return '${difference.inHours}h ago';
    } else if (difference.inMinutes > 0) {
      return '${difference.inMinutes}m ago';
    } else {
      return 'Just now';
    }
  }
}
