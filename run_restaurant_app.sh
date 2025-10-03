#!/bin/bash

# Restaurant App Runner
# Usage: ./run_restaurant_app.sh [mode]
# mode: debug, release (default: debug)

MODE=${1:-"debug"}

echo "Starting restaurant app in $MODE mode..."

# Check memory before starting
MEMORY_USAGE=$(free | grep Mem | awk '{printf "%.1f", $3/$2 * 100.0}')
if (( $(echo "$MEMORY_USAGE > 80" | bc -l) )); then
    echo "High memory usage detected: ${MEMORY_USAGE}%"
    echo "Running memory cleanup..."
    pkill -f flutter 2>/dev/null || true
    pkill -f dart 2>/dev/null || true
    pkill -f java 2>/dev/null || true
    pkill -f gradle 2>/dev/null || true
    sleep 3
fi

# Kill any existing Flutter processes
echo "Stopping existing Flutter processes..."
pkill -f flutter 2>/dev/null || true
pkill -f dart 2>/dev/null || true

# Navigate to app directory
cd "apps/restaurant_app"

echo "Getting dependencies..."
flutter pub get

echo "Building app..."
if [ "$MODE" = "release" ]; then
    echo "Building in release mode..."
    flutter build apk --release
    echo "Release build complete!"
    echo "APK location: build/app/outputs/flutter-apk/app-release.apk"
else
    echo "Building in debug mode..."
    flutter run --debug
fi

echo "App execution complete!"
