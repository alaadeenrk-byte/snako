#!/bin/bash
# Build all Android apps (APK and AAB)

set -e  # Exit on error

echo "Building all Android apps..."
echo ""

# Customer App
echo "Building Customer App..."
cd apps/customer_app
echo "  Building APK..."
flutter build apk --release
echo "  Building AAB..."
flutter build appbundle --release
cd ../..
echo "  Customer App built successfully!"
echo ""

# Driver App
echo "Building Driver App..."
cd apps/driver_app
echo "  Building APK..."
flutter build apk --release
echo "  Building AAB..."
flutter build appbundle --release
cd ../..
echo "  Driver App built successfully!"
echo ""

# Restaurant App
echo "Building Restaurant App..."
cd apps/restaurant_app
echo "  Building APK..."
flutter build apk --release
echo "  Building AAB..."
flutter build appbundle --release
cd ../..
echo "  Restaurant App built successfully!"
echo ""

echo "All apps built successfully!"
echo ""
echo "Output files:"
echo "  Customer App:"
echo "    APK: apps/customer_app/build/app/outputs/flutter-apk/app-release.apk"
echo "    AAB: apps/customer_app/build/app/outputs/bundle/release/app-release.aab"
echo ""
echo "  Driver App:"
echo "    APK: apps/driver_app/build/app/outputs/flutter-apk/app-release.apk"
echo "    AAB: apps/driver_app/build/app/outputs/bundle/release/app-release.aab"
echo ""
echo "  Restaurant App:"
echo "    APK: apps/restaurant_app/build/app/outputs/flutter-apk/app-release.apk"
echo "    AAB: apps/restaurant_app/build/app/outputs/bundle/release/app-release.aab"
echo ""





