# API Keys Configuration Guide

This document explains how to configure API keys for the food delivery app. All sensitive keys are stored in gitignored local configuration files.

## Required API Keys

### 1. Google Maps API Key

**Location:** Used in all three apps (Customer, Driver, Restaurant)

#### For Flutter/Dart Code:
1. **Customer App:**
   - Edit: `apps/customer_app/lib/config/env_config_local.dart`
   - Set: `googleMapsApiKey = 'YOUR_ACTUAL_KEY_HERE'`

2. **Driver App:**
   - Edit: `apps/driver_app/lib/config/env_config_local.dart`
   - Set: `googleMapsApiKey = 'YOUR_ACTUAL_KEY_HERE'`

3. **Restaurant App:**
   - Edit: `apps/restaurant_app/lib/config/env_config_local.dart`
   - Set: `googleMapsApiKey = 'YOUR_ACTUAL_KEY_HERE'`

#### For Android:
1. Create or edit `apps/[app_name]/android/local.properties`
2. Add: `GOOGLE_MAPS_API_KEY=YOUR_ACTUAL_KEY_HERE`
3. The build system will automatically inject this into `AndroidManifest.xml`

#### For iOS:
1. Edit `apps/[app_name]/ios/Runner/Info.plist`
2. Find the `<key>GMSApiKey</key>` entry
3. Replace `YOUR_GOOGLE_MAPS_API_KEY_HERE` with your actual key

**Get your key from:** [Google Cloud Console](https://console.cloud.google.com/apis/credentials)

**Important:** Restrict your API key in Google Cloud Console to:
- Only your app's package names (com.fooddelivery.customer, etc.)
- Only required APIs (Maps SDK for Android, Maps SDK for iOS, Directions API, etc.)
- Your app's SHA-1 fingerprint (for Android)

### 2. Stripe Payment Keys

**Location:** Used for payment processing

#### For Shared Services:
1. Edit: `packages/shared_services/lib/services/stripe_config_local.dart`
2. Replace placeholders with your actual Stripe keys:
   - `testSecretKey` - Get from [Stripe Dashboard > Test API keys](https://dashboard.stripe.com/test/apikeys)
   - `testPublishableKey` - Get from [Stripe Dashboard > Test API keys](https://dashboard.stripe.com/test/apikeys)
   - `liveSecretKey` - Get from [Stripe Dashboard > API keys](https://dashboard.stripe.com/apikeys) (for production)
   - `livePublishableKey` - Get from [Stripe Dashboard > API keys](https://dashboard.stripe.com/apikeys) (for production)

#### For Customer App:
1. Edit: `apps/customer_app/lib/config/stripe_config.dart`
2. Replace placeholders with your actual Stripe test keys

**Get your keys from:** [Stripe Dashboard](https://dashboard.stripe.com/apikeys)

**Security Note:** 
- Never commit live/production Stripe secret keys to version control
- Secret keys should only be used on your backend server, not in client apps
- The `stripe_config_local.dart` file is gitignored and will never be committed

### 3. Firebase Configuration

Firebase configuration files are automatically gitignored:
- `**/google-services.json` (Android)
- `**/GoogleService-Info.plist` (iOS)

These files are downloaded from the Firebase Console and should be placed in:
- Android: `apps/[app_name]/android/app/google-services.json`
- iOS: `apps/[app_name]/ios/Runner/GoogleService-Info.plist`

**Get your files from:** [Firebase Console](https://console.firebase.google.com/)

## File Structure

```
apps/
├── customer_app/
│   ├── lib/config/
│   │   ├── env_config.dart (uses env_config_local.dart)
│   │   └── env_config_local.dart (GITIGNORED - add your keys here)
│   └── android/
│       └── local.properties (GITIGNORED - add GOOGLE_MAPS_API_KEY here)
├── driver_app/
│   ├── lib/config/
│   │   ├── env_config.dart (uses env_config_local.dart)
│   │   └── env_config_local.dart (GITIGNORED - add your keys here)
│   └── android/
│       └── local.properties (GITIGNORED - add GOOGLE_MAPS_API_KEY here)
└── restaurant_app/
    ├── lib/config/
    │   ├── env_config.dart (uses env_config_local.dart)
    │   └── env_config_local.dart (GITIGNORED - add your keys here)
    └── android/
        └── local.properties (GITIGNORED - add GOOGLE_MAPS_API_KEY here)

packages/
└── shared_services/
    └── lib/services/
        └── stripe_config_local.dart (GITIGNORED - add Stripe keys here)
```

## Security Best Practices

1. **Never commit sensitive keys to Git**
   - All `*_local.dart` files are gitignored
   - All `local.properties` files are gitignored
   - All Firebase config files are gitignored

2. **Restrict API keys**
   - Google Maps: Restrict by package name, API, and SHA-1 fingerprint
   - Stripe: Use test keys for development, live keys only in production

3. **Use environment-specific keys**
   - Use test keys for development
   - Use production keys only when deploying to production

4. **Rotate keys if exposed**
   - If a key is accidentally committed, immediately rotate it in the service dashboard
   - Remove the key from Git history using `git filter-branch` or BFG Repo-Cleaner

## Verification

After configuring keys, verify they work:
1. **Google Maps:** Run the app and check if maps load correctly
2. **Stripe:** Test with Stripe's test card numbers (4242 4242 4242 4242)
3. **Firebase:** Check if authentication and Firestore work

## Troubleshooting

### Android: "API key not found"
- Ensure `local.properties` exists in `apps/[app_name]/android/`
- Ensure `GOOGLE_MAPS_API_KEY=your_key` is set in `local.properties`
- Clean and rebuild: `flutter clean && flutter pub get && flutter run`

### iOS: "Google Maps API key not found"
- Ensure `GMSApiKey` is set in `Info.plist`
- Ensure the key is not a placeholder (`YOUR_GOOGLE_MAPS_API_KEY_HERE`)

### Stripe: Payment fails
- Verify keys are set in `stripe_config_local.dart`
- Check that you're using test keys with test card numbers
- Ensure keys are not placeholders


