#!/bin/bash
echo "=========================================="
echo "Getting SHA-1 Fingerprint for Google Maps API Key"
echo "=========================================="
echo ""
echo "For Driver App:"
cd apps/driver_app/android
if [ -f "app/debug.keystore" ]; then
    keytool -list -v -keystore app/debug.keystore -alias androiddebugkey -storepass android -keypass android 2>/dev/null | grep -A 5 "SHA1:"
else
    echo "Debug keystore not found. Using default debug keystore location..."
    keytool -list -v -keystore ~/.android/debug.keystore -alias androiddebugkey -storepass android -keypass android 2>/dev/null | grep -A 5 "SHA1:" || echo "Could not find debug keystore. Please run: keytool -genkey -v -keystore ~/.android/debug.keystore -alias androiddebugkey -storepass android -keypass android -keyalg RSA -keysize 2048 -validity 10000"
fi
echo ""
echo "Package Name: com.fooddelivery.driver_app"
echo ""
echo "=========================================="
echo "Add this SHA-1 to Google Cloud Console:"
echo "1. Go to: https://console.cloud.google.com/apis/credentials"
echo "2. Click on your API key: AIzaSyCiGZ5rmlojq_CEtmGz8x0WGoGtLrYq0Fs"
echo "3. Under 'Application restrictions', select 'Android apps'"
echo "4. Click 'Add an item'"
echo "5. Enter Package name: com.fooddelivery.driver_app"
echo "6. Enter SHA-1 certificate fingerprint (from above)"
echo "7. Click 'Save'"
echo "=========================================="
