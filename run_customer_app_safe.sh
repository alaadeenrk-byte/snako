#!/bin/bash

# Safe Customer App Runner - Optimized for Phone Testing
# Usage: ./run_customer_app_safe.sh [mode]
# mode: debug, release (default: debug)

MODE=${1:-"debug"}

echo " Starting Customer App (Safe Mode) in $MODE mode..."

# Enhanced memory management
echo " Checking system resources..."
MEMORY_USAGE=$(free | grep Mem | awk '{printf "%.1f", $3/$2 * 100.0}')
CPU_LOAD=$(uptime | awk -F'load average:' '{print $2}' | awk '{print $1}' | sed 's/,//')

echo "💾 Memory usage: ${MEMORY_USAGE}%"
echo "🖥️  CPU load: $CPU_LOAD"

# More aggressive cleanup if resources are high
if (( $(echo "$MEMORY_USAGE > 75" | bc -l) )) || (( $(echo "$CPU_LOAD > 2.0" | bc -l) )); then
    echo "⚠️  High resource usage detected!"
    echo "🧹 Running aggressive cleanup..."
    
    # Kill all Flutter/Dart processes
    pkill -f flutter 2>/dev/null || true
    pkill -f dart 2>/dev/null || true
    pkill -f java 2>/dev/null || true
    pkill -f gradle 2>/dev/null || true
    pkill -f android 2>/dev/null || true
    
    # Clear Flutter cache
    flutter clean 2>/dev/null || true
    
    # Wait for cleanup
    sleep 5
    
    echo " Cleanup complete!"
fi

# Kill any existing Flutter processes
echo "🛑 Stopping existing Flutter processes..."
pkill -f flutter 2>/dev/null || true
pkill -f dart 2>/dev/null || true

# Navigate to app directory
cd "apps/customer_app" || {
    echo " Error: Could not navigate to customer_app directory"
    exit 1
}

echo "📱 Setting up Customer App..."

# Check if device is connected
echo "🔍 Checking for connected devices..."
DEVICES=$(flutter devices | grep -E "(android|ios)" | wc -l)

if [ "$DEVICES" -eq 0 ]; then
    echo "⚠️  No devices detected!"
    echo "📱 Please connect your phone and enable USB debugging"
    echo " For Android: Enable Developer Options > USB Debugging"
    echo "🍎 For iOS: Trust this computer when prompted"
    echo ""
    echo "🔄 Waiting for device connection..."
    echo "Press Ctrl+C to cancel"
    
    # Wait for device with timeout
    timeout 60 bash -c 'while [ $(flutter devices | grep -E "(android|ios)" | wc -l) -eq 0 ]; do sleep 2; done' || {
        echo "⏰ Timeout waiting for device. Please check your connection and try again."
        exit 1
    }
fi

echo " Device detected!"

# Get dependencies with memory optimization
echo "📦 Getting dependencies (optimized)..."
flutter pub get --no-example || {
    echo " Error getting dependencies"
    exit 1
}

# Clear build cache to prevent crashes
echo "🧹 Clearing build cache..."
flutter clean
flutter pub get

# Set memory limits for Flutter
export FLUTTER_BUILD_MODE=debug
export GRADLE_OPTS="-Xmx2g -XX:MaxPermSize=512m -XX:+HeapDumpOnOutOfMemoryError"

echo " Building app with memory optimization..."

if [ "$MODE" = "release" ]; then
    echo "📱 Building release APK for phone installation..."
    flutter build apk --release --target-platform android-arm64 || {
        echo " Error building release APK"
        exit 1
    }
    
    echo " Release build complete!"
    echo "📱 APK location: build/app/outputs/flutter-apk/app-release.apk"
    echo "📲 Install the APK on your phone to test"
    
    # Try to install on connected device
    echo "📲 Attempting to install on connected device..."
    flutter install --release || {
        echo "⚠️  Could not auto-install. Please manually install the APK"
    }
    
else
    echo "🐛 Running in debug mode on connected device..."
    echo "📱 Make sure your phone is connected and unlocked"
    
    # Run with memory optimization
    flutter run --debug --verbose || {
        echo " Error running debug mode"
        echo " Try: flutter devices to see available devices"
        exit 1
    }
fi

echo " Customer App execution complete!"
echo "📱 Check your phone for the app!"
