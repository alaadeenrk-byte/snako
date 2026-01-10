# Food Delivery System - Multi-App Platform

A comprehensive food delivery platform built with Flutter, featuring three separate mobile applications for customers, drivers, and restaurants. The platform uses Firebase as the backend and implements real-time order tracking, location services, and payment processing.

## Applications

### 1. Customer App
Mobile application for end-users to browse restaurants, place orders, and track deliveries in real-time.

**Key Features:**
- Restaurant browsing and search
- Menu viewing with categories
- Shopping cart management
- Order placement and tracking
- Real-time driver location tracking
- Payment processing (card, cash, digital wallet)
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
- Payment processing services

## Getting Started

### Prerequisites

- Flutter SDK 3.7.2 or higher
- Dart SDK 3.7.2 or higher
- Firebase account and project
- Google Maps API key
- Android Studio / Xcode (for mobile development)
- VS Code or Android Studio (recommended IDE)

### Installation

1. **Clone the repository**
   ```bash
   git clone <repository-url>
   cd Thesis_project_2026
   ```

2. **Install dependencies for shared packages**
   ```bash
   cd packages/shared_models && flutter pub get
   cd ../shared_services && flutter pub get
   cd ../shared_utils && flutter pub get
   cd ../shared_widgets && flutter pub get
   ```

3. **Install dependencies for each app**
   ```bash
   cd apps/customer_app && flutter pub get
   cd ../driver_app && flutter pub get
   cd ../restaurant_app && flutter pub get
   ```

4. **Firebase Setup**
   - Create a Firebase project
   - Add Android/iOS apps to Firebase
   - Download `google-services.json` (Android) and `GoogleService-Info.plist` (iOS)
   - Place them in respective app directories
   - Configure Firebase in each app

5. **Google Maps API Key**
   - Get API key from Google Cloud Console
   - Add to `apps/customer_app/lib/config/env_config.dart`
   - Add to `apps/driver_app/lib/config/env_config.dart` (if applicable)

## Running the Applications

### Run on Android Device/Emulator
```bash
# Customer App
cd apps/customer_app
flutter run

# Driver App (in new terminal)
cd apps/driver_app
flutter run

# Restaurant App (in new terminal)
cd apps/restaurant_app
flutter run
```

### Run on iOS Simulator
```bash
cd apps/customer_app
flutter run -d ios
```

### Run on Linux Desktop
```bash
cd apps/customer_app
flutter run -d linux
```

### Run on Web
```bash
cd apps/customer_app
flutter run -d chrome
```

### Build Release APK (Android)
```bash
cd apps/customer_app
flutter build apk --release
```

## Deployment

For detailed deployment instructions, see **[DEPLOYMENT_GUIDE.md](DEPLOYMENT_GUIDE.md)**.

### Quick Build Commands

**Build all Android apps:**
```bash
./scripts/build-all-android.sh
```

**Build all iOS apps:**
```bash
./scripts/build-all-ios.sh
```

**Setup Android signing (first time only):**
```bash
./scripts/setup-android-signing.sh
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

1. **Customer** places order → Status: `pending`
2. **Restaurant** confirms order → Status: `confirmed`
3. **Restaurant** starts preparing → Status: `preparing`
4. **Restaurant** marks ready → Status: `ready`
5. **Driver** accepts order → Driver assigned
6. **Driver** picks up → Status: `pickedup`
7. **Driver** delivers → Status: `delivered`

## Key Features

### Real-Time Updates
- Menu items update in real-time when restaurants make changes
- Order status updates propagate instantly across all apps
- Driver location tracking updates in real-time for customers

### Location Services
- Real-time driver location tracking
- Turn-by-turn navigation for drivers
- Geocoding for address conversion
- Background location tracking

### Payment Processing
- Multiple payment methods (card, cash, digital wallet)
- Secure payment handling
- Payment status tracking

### Notifications
- Push notifications for order updates
- Real-time order status notifications
- Driver assignment notifications

## Development

### Clean and Rebuild
```bash
# Clean all packages
cd packages/shared_models && flutter clean && flutter pub get
cd ../shared_services && flutter clean && flutter pub get
cd ../shared_utils && flutter clean && flutter pub get
cd ../shared_widgets && flutter clean && flutter pub get

# Clean and rebuild apps
cd apps/customer_app && flutter clean && flutter pub get
cd ../driver_app && flutter clean && flutter pub get
cd ../restaurant_app && flutter clean && flutter pub get
```

### Code Analysis
```bash
flutter analyze
```

### Run Tests
```bash
flutter test
```

## Recent Updates

### Real-Time Menu Updates
- Customer app now receives real-time updates when restaurants delete menu items
- Menu items disappear immediately when deleted by restaurant

### Driver Location Tracking
- Fixed static Budapest location issue
- Customer app now shows real-time driver location
- Dynamic map updates as driver moves

### Order Deletion
- Improved order deletion in driver app
- Visual feedback for deletable vs non-deletable orders
- Proper handling of active vs completed orders

## Firebase Configuration

### Firestore Collections
- `users` - User accounts
- `restaurants` - Restaurant information
- `menuItems` - Menu items
- `orders` - Order records
- `drivers` - Driver profiles
- `driver_locations` - Real-time driver locations

### Security Rules
- Configured in `firestore.rules`
- User-based access control
- Role-based permissions (customer, driver, restaurant)

## License

This project is part of a thesis project.

## Author

Aminu Iliyasu

## Acknowledgments

- Flutter team for the amazing framework
- Firebase for backend services
- Google Maps for navigation services

---

**Note:** This is a thesis project for academic purposes. Ensure all Firebase credentials and API keys are properly configured before running the applications.



