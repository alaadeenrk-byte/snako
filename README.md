# Snako - Multi-App Food Delivery Platform

Snako is a comprehensive food delivery platform built with Flutter, featuring three separate applications for customers, drivers, and restaurants. The platform uses Firebase as the backend and implements real-time order tracking, location services, and payment processing.

## Snako Brand Identity

The customer, driver, and restaurant apps share the bilingual `snako` / `سناكو` wordmark and smile-and-tongue mark, with matching app icons and launch artwork across the supported platforms. The shared Flutter theme and reusable logo are provided by `packages/shared_widgets`.

| Brand token | Color | Intended use |
| --- | --- | --- |
| Harissa | `#D9341C` | Primary brand color and prominent fills |
| Harissa Text | `#CE321C` | Small text on light backgrounds |
| Semoule | `#FFC83D` | Secondary accents; paired with Café Noir text |
| Café Noir | `#1E1A1D` | Dark surfaces and light-theme text |
| Crème | `#FFF4E3` | Light surfaces and dark-theme text |
| Mint Tea | `#2EC4A0` | Success and status accents, not general body text |

Interface and body typography uses Cairo, Latin display headings use Fraunces, and Noto Naskh Arabic is the Arabic font fallback. The existing app languages and copy remain unchanged. The user-facing name and artwork are Snako; existing Android application IDs and iOS bundle IDs remain unchanged to preserve app and service configuration.

## Table of Contents

1. [Applications](#applications)
2. [Snako Brand Identity](#snako-brand-identity)
3. [Architecture](#architecture)
4. [Prerequisites](#prerequisites)
5. [Installation Guide](#installation-guide)
6. [Configuration](#configuration)
7. [Running the Applications](#running-the-applications)
8. [Configuration Files Reference](#configuration-files-reference)
9. [Troubleshooting](#troubleshooting)
10. [Building Release Versions](#building-release-versions)
11. [Project Structure](#project-structure)
12. [Order Flow](#order-flow)
13. [Firebase Configuration](#firebase-configuration)
14. [Testing](#testing)

## Applications

### 1. Customer App
Mobile application for end-users to browse restaurants, place orders, and track deliveries in real-time.

**Key Features:**
- Restaurant browsing and search
- Menu viewing with categories
- Shopping cart management
- Order placement and tracking
- Real-time driver location tracking
- Payment processing
- Order history
- Address management
- Favorites system
- Push notifications

### 2. Driver App
Mobile application for delivery drivers to accept orders, navigate to locations, and manage deliveries.

**Key Features:**
- Available orders dashboard
- Order acceptance/rejection
- Real-time location tracking
- Turn-by-turn navigation (Google Maps)
- Order status updates (pickup, delivery)
- Earnings tracking
- Driver status management (available/offline)
- Background location tracking
- Order history with deletion

### 3. Restaurant App
Mobile application for restaurant owners to manage menus, orders, and restaurant operations.

**Key Features:**
- Menu management (add, edit, delete items)
- Real-time order management
- Order status updates (confirmed, preparing, ready)
- Driver assignment
- Restaurant status toggle (open/closed)
- Analytics dashboard
- Order history

## Architecture

### Monorepo Structure
```
food-delivery-app-system/
├── apps/
│   ├── customer_app/      # Customer mobile app
│   ├── driver_app/        # Driver mobile app
│   └── restaurant_app/    # Restaurant mobile app
├── packages/
│   ├── shared_models/     # Shared data models
│   ├── shared_services/   # Shared business logic services
│   ├── shared_utils/      # Shared utilities and constants
│   └── shared_widgets/    # Reusable UI components
├── scripts/               # Build and deployment scripts
└── firebase.json          # Firebase configuration
```

### Technology Stack

**Frontend:**
- Flutter 3.7.2+
- Dart 3.7.2+
- Provider (State Management)
- Material Design 3

**Backend:**
- Firebase Authentication
- Cloud Firestore (Real-time database)
- Firebase Storage (Image/file storage)
- Firebase Cloud Messaging (Push notifications)

**Services:**
- Google Maps API (Navigation & geocoding)
- Geolocator (Location services)
- Stripe (Payment processing)

## Prerequisites

Before you begin, ensure you have the following installed:

- **Flutter SDK 3.7.2 or higher** - [Install Flutter](https://flutter.dev/docs/get-started/install)
- **Dart SDK 3.7.2 or higher** (comes with Flutter)
- **Android Studio** or **Xcode** (for mobile development)
- **VS Code** or **Android Studio** (recommended IDE)
- **Firebase account** - [Create Firebase Project](https://console.firebase.google.com/)
- **Node.js 22** - required to build and deploy the Firebase Functions backend
- **Google Maps API key** - [Get API Key](https://console.cloud.google.com/apis/credentials)
- **Stripe account** (optional, for payment testing) - [Stripe Dashboard](https://dashboard.stripe.com/)

**Verify Flutter Installation:**
```bash
flutter doctor
```

## Installation Guide

### Step 1: Open the Project Root

Open a terminal in the repository root (the directory containing this README). Run the following installation commands from there.

### Step 2: Install Dependencies

**Option A: Automated Installation (Recommended)**

Run this script to install all dependencies automatically:

```bash
# Make script executable (if needed)
chmod +x scripts/install-dependencies.sh

# Install dependencies for all shared packages and apps
./scripts/install-dependencies.sh
```

**Option B: Manual Installation**

```bash
# Install shared packages
cd packages/shared_models && flutter pub get && cd ../..
cd packages/shared_services && flutter pub get && cd ../..
cd packages/shared_utils && flutter pub get && cd ../..
cd packages/shared_widgets && flutter pub get && cd ../..

# Install app dependencies
cd apps/customer_app && flutter pub get && cd ../..
cd apps/driver_app && flutter pub get && cd ../..
cd apps/restaurant_app && flutter pub get && cd ../..
```

## Configuration

### Step 1: Configure Firebase

#### 1.1 Isolated Project

The configured Snako project is `food-delivery-mvp-2026` (project number
`841716196771`). Do not select or deploy to any other Firebase project. Always
pass this ID explicitly to Firebase CLI commands; do not use `firebase use`.

The Customer, Driver, and Restaurant Android, iOS, and Web apps are registered
in this project. Their generated `firebase_options.dart` and Android
`google-services.json` files are in their respective app folders. Startup uses
these project-specific options.

#### 1.2 Enable and provision Firebase services

Complete these steps in the Firebase Console with
`food-delivery-mvp-2026` selected:

1. **Authentication:** enable the Email/Password sign-in provider.
2. **Cloud Firestore:** enable the Cloud Firestore API, then create the
   `(default)` Standard database in `eur3` with delete protection. The current
   Firestore rules must be hardened before deployment; do not use test mode.
3. **Storage:** attach billing if required and create the default bucket in
   `eur3`. Deploy `storage.rules` only after verifying the project ID.
4. **Cloud Messaging:** Android app registrations are configured for FCM.
   iOS push delivery additionally requires APNs credentials in Firebase.
5. **Cloud Functions and Scheduler:** enable billing for the project before
   deployment; the scheduled affiliate activity check requires Cloud Scheduler.

Firebase Cloud Functions are configured under `functions/` for secure
affiliate enrollment, referral approval counters, and the admin launch-condition
alert. They must be deployed to the configured project before affiliate
enrollment or server-maintained counters can work. Stripe keys are placeholders;
live Stripe processing remains optional and is not deployed.

Customer checkout currently supports cash on delivery. Online card payments
through Dahabiya (Edahabia, Algérie Poste) and CIB are displayed as **Coming soon** and
cannot be selected or charged yet. The payment-method screens do not collect
new card details while these integrations are unavailable.

### Affiliate program

The customer and driver apps allow eligible accounts to enroll; the first 1,000
enrollments are assigned a permanent place. Enrolled affiliates can share driver
and restaurant registration links. Customer-app links remain freely shareable
but do not carry referral attribution. Each referred driver or restaurant is
counted once after account approval. Enrollment, referral attribution, and
counters are written by callable/triggered Cloud Functions, not trusted to app
clients.

Commissions are not active while subscriptions are free. The profile explains
the proposed 40% of collected subscription payments for up to 18 months,
starting with the first paid month; cancelled months earn nothing, and refunds
are deducted from a later payout. Payouts are planned to be handled manually
outside the app. No subscription billing or commission payout ledger is
implemented yet.

Restaurant and driver profiles, plus individual menu items, have public Snako
landing links that can be shared or copied from their apps. Cloud Functions
publish sanitized records to `publicRestaurantProfiles`, `publicDriverProfiles`,
and `publicMenuItems`; Firestore rules allow public reads of these projections
but deny client writes. Driver landing pages expose only the driver's name,
photo, vehicle type, verification, rating, and delivery count—not contact,
license, or location data. The `/share` Hosting rewrite serves server-rendered
Open Graph and Twitter metadata for social previews, while its page links to the
interactive customer-app landing page. Deploy the Functions, Firestore rules,
and customer Hosting rewrite alongside the app builds for public links to work.

The scheduled function measures each Algeria calendar day as qualifying when at
least 70% (rounded up) of approved, active restaurants each have 10 or more
delivered orders. Once seven distinct days in one calendar month qualify, it
creates a persistent admin-panel alert. This metric is for launch readiness;
it does not automatically enable billing or commission payments.

### Step 2: Configure Google Maps API Key

Create a replacement API key under the Google Cloud project associated with
`food-delivery-mvp-2026` after confirming billing. Enable only the Maps APIs the
apps use and restrict the key to the matching Android package/SHA-1, iOS bundle
IDs, or web referrers. Never use a key belonging to another Firebase project.

The app reads the key from build/runtime configuration; do not hardcode it:

- Android: set `GOOGLE_MAPS_API_KEY` in each app's ignored
  `android/local.properties`.
- Flutter Web: pass
  `--dart-define=GOOGLE_MAPS_API_KEY=<restricted-key>` when building.
- iOS: set the `GMSApiKey` value in each app's `ios/Runner/Info.plist`.

Do not paste API keys into source files, documentation, or chat.

### Step 3: Configure Stripe (Optional - for payment testing)

#### 3.1 Get Stripe Test Keys

1. Go to [Stripe Dashboard](https://dashboard.stripe.com/)
2. Navigate to **Developers** → **API keys**
3. Under **Test mode**, copy:
   - **Publishable key** (starts with `pk_test_`)
   - **Secret key** (starts with `sk_test_`)

#### 3.2 Configure Stripe in Shared Services

Create `packages/shared_services/lib/services/stripe_config_local.dart`:
```dart
class StripeConfigLocal {
  static const String testSecretKey = 'sk_test_YOUR_SECRET_KEY_HERE';
  static const String testPublishableKey = 'pk_test_YOUR_PUBLISHABLE_KEY_HERE';
  
  // For production (use only when deploying)
  static const String liveSecretKey = 'sk_live_YOUR_LIVE_SECRET_KEY';
  static const String livePublishableKey = 'pk_live_YOUR_LIVE_PUBLISHABLE_KEY';
}
```

#### 3.3 Configure Stripe in Customer App

Edit `apps/customer_app/lib/config/stripe_config.dart` and set the publishable key:
```dart
static const String publishableKey = 'pk_test_YOUR_PUBLISHABLE_KEY_HERE';
```

**Note:** Use test keys for development. Only use live keys when deploying to production.

## Running the Applications

### On Android Device/Emulator

**Customer App:**
```bash
cd apps/customer_app
flutter run
```

**Driver App:**
```bash
cd apps/driver_app
flutter run
```

**Restaurant App:**
```bash
cd apps/restaurant_app
flutter run
```

**Tip:** Run each app in a separate terminal window to test the full system.

### On iOS Simulator

```bash
cd apps/customer_app
flutter run -d ios
```

### On Web Browser

```bash
cd apps/customer_app
flutter run -d chrome
```

### List Available Devices

```bash
flutter devices
```

## Configuration Files Reference

### Required Configuration Files

All configuration files are gitignored for security. You must create them before running the apps.

#### File Structure

```
apps/
├── customer_app/
│   ├── lib/config/
│   │   └── env_config_local.dart          ← Google Maps API key (Dart)
│   └── android/
│       ├── local.properties               ← Google Maps API key (Android)
│       └── app/
│           └── google-services.json      ← Firebase config (Android)
├── driver_app/
│   ├── lib/config/
│   │   └── env_config_local.dart          ← Google Maps API key (Dart)
│   └── android/
│       ├── local.properties               ← Google Maps API key (Android)
│       └── app/
│           └── google-services.json      ← Firebase config (Android)
└── restaurant_app/
    ├── lib/config/
    │   └── env_config_local.dart          ← Google Maps API key (Dart)
    └── android/
        ├── local.properties               ← Google Maps API key (Android)
        └── app/
            └── google-services.json      ← Firebase config (Android)

packages/
└── shared_services/
    └── lib/services/
        └── stripe_config_local.dart       ← Stripe keys (optional)
```

#### Configuration Checklist

Before running, verify these files exist:

**Required Files:**
- [ ] `apps/customer_app/lib/config/env_config_local.dart`
- [ ] `apps/driver_app/lib/config/env_config_local.dart`
- [ ] `apps/restaurant_app/lib/config/env_config_local.dart`
- [ ] `apps/customer_app/android/local.properties`
- [ ] `apps/driver_app/android/local.properties`
- [ ] `apps/restaurant_app/android/local.properties`
- [ ] `apps/customer_app/android/app/google-services.json`
- [ ] `apps/driver_app/android/app/google-services.json`
- [ ] `apps/restaurant_app/android/app/google-services.json`

**Optional Files (for payment testing):**
- [ ] `packages/shared_services/lib/services/stripe_config_local.dart`
- [ ] `apps/customer_app/lib/config/stripe_config.dart` (update with key)

**iOS Files (if deploying to iOS):**
- [ ] `apps/customer_app/ios/Runner/GoogleService-Info.plist`
- [ ] `apps/driver_app/ios/Runner/GoogleService-Info.plist`
- [ ] `apps/restaurant_app/ios/Runner/GoogleService-Info.plist`
- [ ] Updated `Info.plist` files with Google Maps API key

### Security Notes

- All `*_local.dart` files are gitignored and will never be committed
- All `local.properties` files are gitignored
- The Firebase client configuration files for these three apps are project-specific and are not server credentials
- Never commit sensitive keys to version control
- Use test keys for development
- Use production keys only when deploying to production

## Troubleshooting

### "API key not found" Error

**Symptoms:**
- Maps don't load
- Error message about missing API key

**Solutions:**
1. Verify `local.properties` exists in each app's `android/` directory
2. Check that `GOOGLE_MAPS_API_KEY=your_key` is set correctly (no spaces around `=`)
3. Verify `env_config_local.dart` exists and contains the API key
4. Clean and rebuild:
   ```bash
   flutter clean
   flutter pub get
   flutter run
   ```

### Firebase Connection Issues

**Symptoms:**
- Authentication fails
- Firestore operations don't work
- App crashes on startup

**Solutions:**
1. Verify `google-services.json` files are in correct locations:
   - `apps/[app_name]/android/app/google-services.json`
2. Check Firebase project settings match package names exactly
3. Ensure Firebase services are enabled in Firebase Console:
   - Authentication (Email/Password)
   - Firestore Database
   - Storage
   - Cloud Messaging
4. Verify you're using the correct Firebase project
5. Check Firebase project is not paused or deleted

### Build Errors

**Symptoms:**
- Gradle build fails
- Dependency resolution errors
- Compilation errors

**Solutions:**
1. Run `flutter doctor` to check Flutter setup:
   ```bash
   flutter doctor -v
   ```
2. Ensure all dependencies are installed:
   ```bash
   # In each package and app directory
   flutter pub get
   ```
3. Clean build:
   ```bash
   flutter clean
   flutter pub get
   flutter run
   ```
4. Check Flutter and Dart versions are compatible:
   ```bash
   flutter --version
   ```

### iOS Build Issues

**Symptoms:**
- Xcode build fails
- Pod installation errors
- Code signing issues

**Solutions:**
1. Ensure Xcode is installed and command line tools are set up:
   ```bash
   xcode-select --install
   ```
2. Install CocoaPods dependencies:
   ```bash
   cd apps/customer_app/ios
   pod install
   cd ../..
   ```
3. Open workspace in Xcode (not project):
   ```bash
   open apps/customer_app/ios/Runner.xcworkspace
   ```
4. Configure signing in Xcode:
   - Select your development team
   - Enable "Automatically manage signing"

### Maps Not Displaying

**Symptoms:**
- Blank map screen
- "For development purposes only" watermark

**Solutions:**
1. Verify Google Maps API key is correct
2. Check API key restrictions in Google Cloud Console
3. Ensure required APIs are enabled:
   - Maps SDK for Android
   - Maps SDK for iOS
   - Directions API
   - Geocoding API
4. Verify billing is enabled in Google Cloud Console (required for Maps API)

### Payment Processing Issues

**Symptoms:**
- Payment fails
- Stripe errors

**Solutions:**
1. Verify Stripe keys are set in `stripe_config_local.dart`
2. Check you're using test keys with test card numbers:
   - Test card: `4242 4242 4242 4242`
   - Any future expiry date
   - Any 3-digit CVC
3. Ensure keys are not placeholders
4. Check Stripe dashboard for error logs

## Building Release Versions

### Build Android APK

```bash
cd apps/customer_app
flutter build apk --release
# Output: build/app/outputs/flutter-apk/app-release.apk
```

### Build Android App Bundle (for Google Play Store)

```bash
cd apps/customer_app
flutter build appbundle --release
# Output: build/app/outputs/bundle/release/app-release.aab
```

### Build All Apps at Once

```bash
# Build all Android apps (APK and AAB)
./scripts/build-all-android.sh
```

### Build iOS App

```bash
cd apps/customer_app
flutter build ios --release --no-codesign
```

Then open in Xcode to archive and sign:
```bash
open apps/customer_app/ios/Runner.xcworkspace
```

## Project Structure

### Shared Packages

#### `shared_models`
Contains all data models used across applications:
- `User`, `Restaurant`, `Order`, `MenuItem`, `Driver`
- Enums: `OrderStatus`, `PaymentStatus`, `UserType`, etc.

#### `shared_services`
Business logic and Firebase services:
- `FirestoreService` - Database operations
- `AuthService` - Authentication
- `LocationTrackingService` - Real-time location tracking
- `OrderManagementService` - Order processing
- `PaymentService` - Payment processing
- `NotificationService` - Push notifications

#### `shared_utils`
Utilities and constants:
- `AppConstants` - App-wide constants
- `Formatters` - Data formatting utilities

#### `shared_widgets`
Reusable UI components:
- `LoadingWidget`, `ErrorWidget`, `EmptyStateWidget`

### App Structure

Each app follows a similar structure:
```
app_name/
├── lib/
│   ├── main.dart              # App entry point
│   ├── config/                # Configuration files
│   ├── providers/             # State management (Provider)
│   ├── screens/               # UI screens
│   ├── services/              # App-specific services
│   └── widgets/               # App-specific widgets
├── android/                   # Android-specific files
├── ios/                       # iOS-specific files
└── pubspec.yaml              # Dependencies
```

## Order Flow

The complete order lifecycle:

1. **Customer** places order → Status: `pending`
2. **Restaurant** confirms order → Status: `confirmed`
3. **Restaurant** starts preparing → Status: `preparing`
4. **Restaurant** marks ready → Status: `ready`
5. **Driver** accepts order → Driver assigned
6. **Driver** picks up → Status: `pickedup`
7. **Driver** delivers → Status: `delivered`

## Firebase Configuration

### Firestore Collections

- `users` - User accounts and profiles
- `restaurants` - Restaurant information
- `menuItems` - Menu items for restaurants
- `orders` - Order records
- `drivers` - Driver profiles
- `driver_locations` - Real-time driver locations

### Security Rules

Rules are defined in `firestore.rules` and `storage.rules`. The current
Firestore rules are not deployment-ready: clients can write their own role
field and several sensitive collections allow broad authenticated writes.
Harden and test these rules before deploying them; never start in test mode.

### Deploy Firebase Rules

```bash
# First verify the active target is food-delivery-mvp-2026.
# Deploy only after provisioning the database and reviewing the rules.
firebase --project food-delivery-mvp-2026 deploy --only firestore:rules,firestore:indexes

# Deploy Storage rules
firebase --project food-delivery-mvp-2026 deploy --only storage
```

Never use an unqualified `firebase deploy` or `firebase use`; explicitly pass
the new project ID on every deployment command.

### Web Hosting

The root `firebase.json` maps each Flutter web build to a separate Firebase
Hosting site:

- Customer: `food-delivery-mvp-2026-customer`
- Driver: `food-delivery-mvp-2026-driver`
- Restaurant: `food-delivery-mvp-2026-restaurant`

Build each app under its own folder (`flutter build web --release`), then deploy
all three sites with:

```bash
firebase --project food-delivery-mvp-2026 deploy --only hosting
```

Do not deploy until Firebase services and rules are ready and a restricted
Google Maps key has been configured.

## Testing

### Run Tests

```bash
# Run all tests
flutter test

# Run tests for a specific package
cd packages/shared_models
flutter test
```

### Code Analysis

```bash
# Analyze code for issues
flutter analyze

# Analyze specific app
cd apps/customer_app
flutter analyze
```

### Test on Multiple Devices

```bash
# List available devices
flutter devices

# Run on specific device
flutter run -d <device_id>
```

## Additional Resources

- [Flutter Documentation](https://flutter.dev/docs)
- [Firebase Documentation](https://firebase.google.com/docs)
- [Google Maps Flutter Plugin](https://pub.dev/packages/google_maps_flutter)
- [Stripe Documentation](https://stripe.com/docs)

## Contact

Snako — hello@enginex.ink

## License

Copyright © 2026 Snako. All rights reserved.

---

**Need Help?** If you encounter any issues during setup, please check the Troubleshooting section above or refer to the Flutter documentation.
