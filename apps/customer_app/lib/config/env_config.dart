import 'package:shared_utils/shared_utils.dart';

class EnvConfig {
  // Provide the key at build time with --dart-define=GOOGLE_MAPS_API_KEY=...
  static const String googleMapsApiKey = String.fromEnvironment(
    'GOOGLE_MAPS_API_KEY',
    defaultValue: MapsConfig.apiKey,
  );

  // Location Configuration (Algiers, Algeria)
  static const double defaultLatitude = 36.7538;
  static const double defaultLongitude = 3.0588;
  static const String defaultCity = 'Algiers';
  static const String defaultCountry = 'Algeria';

  // Map Configuration
  static const double defaultZoomLevel = 15.0;
  static const double searchRadiusKm = 10.0;
  static const int maxSearchResults = 50;

  // Development Configuration
  static const bool debugMode = true;
  static const bool enableAnalytics = true;
  static const bool enableCrashReporting = true;
  static const String logLevel = 'debug';

  // Notification Configuration
  static const String notificationChannelId = 'food_delivery_notifications';
  static const String notificationChannelName = 'snako Updates';

  // Security Configuration
  static const bool enableSslPinning = true;
  static const int apiTimeoutSeconds = 30;
  static const int maxRetryAttempts = 3;

  // App Configuration
  static const String appName = 'snako';
  static const String appVersion = '1.0.0';
  static const String appEnvironment = 'development';

  // Package Configuration
  static const String packageName = 'com.fooddelivery.customer';
  static const String bundleId = 'com.fooddelivery.customer';

  // Feature Flags
  static const bool enableRealTimeTracking = true;
  static const bool enablePushNotifications = true;
  static const bool enableOfflineMode = true;
  static const bool enableDarkMode = true;
  static const bool enableMultiLanguage = false;

  // Performance Configuration
  static const int imageCacheSize = 100;
  static const int maxImageSizeMB = 5;
  static const int maxLocalStorageMB = 50;
  static const bool enableStorageEncryption = true;

  // Network Configuration
  static const int connectionTimeoutSeconds = 10;
  static const int readTimeoutSeconds = 30;
  static const int writeTimeoutSeconds = 30;
  static const int maxRequestsPerMinute = 60;
  static const int maxRequestsPerHour = 1000;

  // User Experience
  static const int animationDurationMs = 300;
  static const int splashScreenDurationMs = 2000;
  static const int loadingTimeoutSeconds = 10;

  // Accessibility
  static const bool enableScreenReaderSupport = true;
  static const bool enableHighContrastMode = true;
  static const bool enableLargeTextMode = true;

  // Internationalization
  static const String defaultLanguage = 'en';
  static const List<String> supportedLanguages = ['en', 'hu'];
  static const bool enableRtlSupport = false;

  // Privacy and Compliance
  static const bool gdprCompliant = true;
  static const bool cookieConsentRequired = false;
  static const String dataProcessingLawfulBasis = 'consent';
  static const int dataRetentionDays = 365;

  // Third-party Services
  static const bool googleAnalyticsEnabled = true;
  static const bool facebookAnalyticsEnabled = false;
  static const bool twitterAnalyticsEnabled = false;

  // Development Tools
  static const bool hotReloadEnabled = true;
  static const bool debugPrintEnabled = true;
  static const bool verboseLogging = true;
  static const bool enableDebugTools = true;
  static const bool enablePerformanceOverlay = false;
  static const bool enableSemanticsDebugger = false;

  // Testing Configuration
  static const bool testMode = false;
  static const bool mockApiResponses = false;
  static const bool useTestData = false;

  // Build Configuration
  static const String buildType = 'debug';
  static const int minSdkVersion = 21;
  static const int targetSdkVersion = 34;
  static const int compileSdkVersion = 34;

  // App Store Configuration
  static const String appStoreId =
      'YOUR_APP_STORE_ID'; // App Store ID placeholder
  static const String playStorePackageName = 'com.fooddelivery.customer';

  // Analytics Configuration
  static const String gaMeasurementId = 'G-XXXXXXXXXX';
  static const bool firebaseAnalyticsEnabled = true;

  // Error Handling
  static const bool enableErrorReporting = true;
  static const String errorReportingUrl =
      'https://your-error-reporting-service.com'; // Error reporting service URL

  // Backup Configuration
  static const bool enableAutoBackup = true;
  static const int backupIntervalHours = 24;
  static const int maxBackupFiles = 7;

  // Monitoring Configuration
  static const bool enablePerformanceMonitoring = true;
  static const double monitoringSampleRate = 0.1;
}
