# Food Delivery System - Multi-App Platform

A comprehensive food delivery platform built with Flutter, featuring three separate mobile applications for customers, drivers, and restaurants. The platform uses Firebase as the backend and implements real-time order tracking, location services, and payment processing.

## Table of Contents

1. [Applications](#applications)
2. [Architecture](#architecture)
3. [Prerequisites](#prerequisites)
4. [Installation Guide](#installation-guide)
5. [Configuration](#configuration)
6. [Running the Applications](#running-the-applications)
7. [Configuration Files Reference](#configuration-files-reference)
8. [Troubleshooting](#troubleshooting)
9. [Building Release Versions](#building-release-versions)
10. [Project Structure](#project-structure)
11. [Order Flow](#order-flow)
12. [Firebase Configuration](#firebase-configuration)
13. [Testing](#testing)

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
Thesis_project_2026/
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
- **Google Maps API key** - [Get API Key](https://console.cloud.google.com/apis/credentials)
- **Stripe account** (optional, for payment testing) - [Stripe Dashboard](https://dashboard.stripe.com/)

**Verify Flutter Installation:**
```bash
flutter doctor
```

## Installation Guide

### Step 1: Extract and Navigate

```bash
# Extract the project zip file
unzip Thesis_project_2026.zip
cd Thesis_project_2026
```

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

#### 1.1 Create Firebase Project

1. Go to [Firebase Console](https://console.firebase.google.com/)
2. Click "Add project" or select an existing project
3. Follow the setup wizard to create your project

#### 1.2 Add Android Apps to Firebase

For each app (Customer, Driver, Restaurant):

1. Go to **Project Settings** → **Your apps** → **Add app** → **Android**
2. Enter the package names:
   - **Customer App:** `com.fooddelivery.customer_app`
   - **Driver App:** `com.fooddelivery.driver_app`
   - **Restaurant App:** `com.fooddelivery.restaurant_app`
3. Download the `google-services.json` file for each app
4. Place the files in the following locations:
   - `apps/customer_app/android/app/google-services.json`
   - `apps/driver_app/android/app/google-services.json`
   - `apps/restaurant_app/android/app/google-services.json`

#### 1.3 Add iOS Apps to Firebase (if deploying to iOS)

For each app:

1. Go to **Project Settings** → **Your apps** → **Add app** → **iOS**
2. Enter the bundle IDs:
   - **Customer App:** `com.fooddelivery.customerApp`
   - **Driver App:** `com.fooddelivery.driverApp`
   - **Restaurant App:** `com.fooddelivery.restaurantApp`
3. Download the `GoogleService-Info.plist` file for each app
4. Place the files in:
   - `apps/customer_app/ios/Runner/GoogleService-Info.plist`
   - `apps/driver_app/ios/Runner/GoogleService-Info.plist`
   - `apps/restaurant_app/ios/Runner/GoogleService-Info.plist`

#### 1.4 Enable Firebase Services

In Firebase Console, enable the following services:

1. **Authentication:**
   - Go to **Authentication** → **Sign-in method**
   - Enable **Email/Password** provider

2. **Firestore Database:**
   - Go to **Firestore Database** → **Create database**
   - Start in **test mode** (for development)
   - Choose a location for your database

3. **Storage:**
   - Go to **Storage** → **Get started**
   - Start in **test mode** (for development)

4. **Cloud Messaging:**
   - Go to **Cloud Messaging**
   - FCM is automatically enabled when you add apps

### Step 2: Configure Google Maps API Key

#### 2.1 Get Google Maps API Key

1. Go to [Google Cloud Console](https://console.cloud.google.com/)
2. Create a new project or select an existing one
3. Go to **APIs & Services** → **Credentials**
4. Click **Create Credentials** → **API Key**
5. Copy your API key

#### 2.2 Enable Required APIs

In Google Cloud Console, enable these APIs:
- Maps SDK for Android
- Maps SDK for iOS
- Directions API
- Geocoding API

#### 2.3 Configure API Key Restrictions (Recommended)

For security, restrict your API key:

1. Click on your API key to edit it
2. Under **Application restrictions:**
   - For Android: Add package names and SHA-1 certificate fingerprint
   - For iOS: Add bundle identifiers
3. Under **API restrictions:**
   - Restrict to only the APIs listed above

#### 2.4 Add API Key to Flutter/Dart Code

For each app, create the configuration file:

**Customer App:**
Create `apps/customer_app/lib/config/env_config_local.dart`:
```dart
class EnvConfigLocal {
  static const String googleMapsApiKey = 'YOUR_GOOGLE_MAPS_API_KEY_HERE';
}
```

**Driver App:**
Create `apps/driver_app/lib/config/env_config_local.dart`:
```dart
class EnvConfigLocal {
  static const String googleMapsApiKey = 'YOUR_GOOGLE_MAPS_API_KEY_HERE';
}
```

**Restaurant App:**
Create `apps/restaurant_app/lib/config/env_config_local.dart`:
```dart
class EnvConfigLocal {
  static const String googleMapsApiKey = 'YOUR_GOOGLE_MAPS_API_KEY_HERE';
}
```

#### 2.5 Add API Key to Android

For each app, create or edit the `local.properties` file:

**Customer App:**
Create `apps/customer_app/android/local.properties`:
```
GOOGLE_MAPS_API_KEY=YOUR_GOOGLE_MAPS_API_KEY_HERE
```

**Driver App:**
Create `apps/driver_app/android/local.properties`:
```
GOOGLE_MAPS_API_KEY=YOUR_GOOGLE_MAPS_API_KEY_HERE
```

**Restaurant App:**
Create `apps/restaurant_app/android/local.properties`:
```
GOOGLE_MAPS_API_KEY=YOUR_GOOGLE_MAPS_API_KEY_HERE
```

#### 2.6 Add API Key to iOS

For each app, edit the `Info.plist` file:

1. Open `apps/customer_app/ios/Runner/Info.plist`
2. Find the `<key>GMSApiKey</key>` entry
3. Replace `YOUR_GOOGLE_MAPS_API_KEY_HERE` with your actual API key
4. Repeat for `driver_app` and `restaurant_app`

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
- All Firebase configuration files (`google-services.json`, `GoogleService-Info.plist`) are gitignored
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

Security rules are configured in `firestore.rules`:
- User-based access control
- Role-based permissions (customer, driver, restaurant)
- Data validation rules

### Deploy Firebase Rules

```bash
# Deploy Firestore rules
firebase deploy --only firestore:rules

# Deploy Storage rules
firebase deploy --only storage

# Deploy all Firebase configuration
firebase deploy
```

**Note:** Ensure you're logged in to Firebase CLI:
```bash
firebase login
firebase use --add  # Select your project
```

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

## Author

**Aminu Iliyasu**

## License

This project is part of a thesis project for academic purposes.

---

**Need Help?** If you encounter any issues during setup, please check the Troubleshooting section above or refer to the Flutter documentation.
