#!/bin/bash
# Build all iOS apps

set -e  # Exit on error

echo "Building all iOS apps..."
echo ""

# Customer App
echo "Building Customer App..."
cd apps/customer_app
flutter build ios --release --no-codesign
cd ../..
echo "  Customer App built successfully!"
echo ""

# Driver App
echo "Building Driver App..."
cd apps/driver_app
flutter build ios --release --no-codesign
cd ../..
echo "  Driver App built successfully!"
echo ""

# Restaurant App
echo "Building Restaurant App..."
cd apps/restaurant_app
flutter build ios --release --no-codesign
cd ../..
echo "  Restaurant App built successfully!"
echo ""

echo "All iOS apps built successfully!"
echo ""
echo "Next steps:"
echo "  1. Open each app in Xcode:"
echo "     - open apps/customer_app/ios/Runner.xcworkspace"
echo "     - open apps/driver_app/ios/Runner.xcworkspace"
echo "     - open apps/restaurant_app/ios/Runner.xcworkspace"
echo "  2. Configure signing in Xcode"
echo "  3. Archive and upload to App Store Connect"
echo ""





