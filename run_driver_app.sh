#!/bin/bash
# Script to run driver app without freezing the computer

cd "$(dirname "$0")/apps/driver_app"

echo "🚀 Starting driver app..."
echo "This will run in the background. Check your device for the app."
echo ""

# Run flutter run in background with output redirected
nohup flutter run > /tmp/driver_app.log 2>&1 &
FLUTTER_PID=$!

echo "Flutter process started with PID: $FLUTTER_PID"
echo "Logs are being written to: /tmp/driver_app.log"
echo ""
echo "To view logs: tail -f /tmp/driver_app.log"
echo "To stop the app: kill $FLUTTER_PID"
echo ""
echo "Waiting for initial build to complete..."

# Wait a bit and show some output
sleep 5

if ps -p $FLUTTER_PID > /dev/null; then
    echo "✅ App is building in the background..."
    echo "Check your Android device - the app should install shortly."
else
    echo "❌ Build failed. Check logs: cat /tmp/driver_app.log"
fi
