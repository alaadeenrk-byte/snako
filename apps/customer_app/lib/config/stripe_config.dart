class StripeConfig {
  // Stripe API Keys - Replace with your actual keys
  // Get these from your Stripe Dashboard: https://dashboard.stripe.com/apikeys
  
  // Test keys (for development)
  static const String publishableKey = 'pk_test_51234567890abcdef'; // Replace with your test publishable key
  static const String secretKey = 'sk_test_51234567890abcdef'; // Replace with your test secret key
  
  // Production keys (for production)
  // static const String publishableKey = 'pk_live_...'; // Replace with your live publishable key
  // static const String secretKey = 'sk_live_...'; // Replace with your live secret key
  
  // Webhook endpoint (for handling payment events)
  static const String webhookEndpoint = 'https://your-domain.com/webhook/stripe';
  
  // Currency settings
  static const String defaultCurrency = 'HUF';
  static const String defaultCountry = 'HU';
  
  // Payment method settings
  static const List<String> supportedPaymentMethods = [
    'card',
    'ideal',
    'sepa_debit',
    'sofort',
  ];
  
  // Test card numbers for development
  static const Map<String, String> testCards = {
    'Visa': '4242424242424242',
    'Visa (debit)': '4000056655665556',
    'Mastercard': '5555555555554444',
    'American Express': '378282246310005',
    'Discover': '6011111111111117',
    'Diners Club': '30569309025904',
    'JCB': '3530111333300000',
  };
  
  // Test card details
  static const String testCvv = '123';
  static const String testExpiryMonth = '12';
  static const String testExpiryYear = '2025';
  static const String testCardholderName = 'Test User';
}









