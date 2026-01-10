#!/bin/bash
# Automated Deployment Script for Food Delivery Apps
# This script automates what can be automated and provides guidance for manual steps
# Usage: ./scripts/deploy.sh [--non-interactive]

set -e  # Exit on error

# Check for non-interactive mode
NON_INTERACTIVE=false
if [[ "$1" == "--non-interactive" ]] || [[ "$1" == "-y" ]]; then
    NON_INTERACTIVE=true
fi

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Project root
PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$PROJECT_ROOT"

echo -e "${BLUE}========================================${NC}"
echo -e "${BLUE}  Food Delivery Apps - Deployment${NC}"
echo -e "${BLUE}========================================${NC}"
echo ""

# Function to print status
print_status() {
    echo -e "${GREEN}✓${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}⚠${NC} $1"
}

print_error() {
    echo -e "${RED}✗${NC} $1"
}

print_info() {
    echo -e "${BLUE}ℹ${NC} $1"
}

# Step 1: Pre-deployment checks
echo -e "${BLUE}Step 1: Pre-deployment Checks${NC}"
echo "----------------------------------------"

# Check Flutter
if ! command -v flutter &> /dev/null; then
    print_error "Flutter not found. Please install Flutter SDK."
    exit 1
fi
FLUTTER_VERSION=$(flutter --version | head -n 1)
print_status "Flutter found: $FLUTTER_VERSION"

# Check Firebase CLI
if ! command -v firebase &> /dev/null; then
    print_warning "Firebase CLI not found. Firebase deployment will be skipped."
    FIREBASE_AVAILABLE=false
else
    FIREBASE_VERSION=$(firebase --version)
    print_status "Firebase CLI found: $FIREBASE_VERSION"
    FIREBASE_AVAILABLE=true
fi

# Check if signing is configured
SIGNING_CONFIGURED=true
for app in customer_app driver_app restaurant_app; do
    if [ ! -f "apps/$app/android/key.properties" ]; then
        SIGNING_CONFIGURED=false
        break
    fi
done

if [ "$SIGNING_CONFIGURED" = false ]; then
    print_warning "Android signing not configured. Release builds will use debug keys."
    print_info "Run './scripts/setup-android-signing.sh' to set up production signing."
    if [ "$NON_INTERACTIVE" = false ]; then
        echo ""
        read -p "Continue with debug signing? (y/n) " -n 1 -r
        echo ""
        if [[ ! $REPLY =~ ^[Yy]$ ]]; then
            print_info "Run './scripts/setup-android-signing.sh' first, then rerun this script."
            exit 0
        fi
    else
        print_info "Non-interactive mode: Continuing with debug signing..."
    fi
else
    print_status "Android signing configured"
fi

# Check API keys
print_info "Verifying API key configuration..."
MISSING_KEYS=false
for app in customer_app driver_app restaurant_app; do
    if [ ! -f "apps/$app/lib/config/env_config_local.dart" ]; then
        print_warning "Missing env_config_local.dart for $app"
        MISSING_KEYS=true
    fi
    if [ ! -f "apps/$app/android/local.properties" ]; then
        print_warning "Missing local.properties for $app Android"
        MISSING_KEYS=true
    fi
done

if [ "$MISSING_KEYS" = true ]; then
    print_warning "Some API keys may be missing. See KEYS_SETUP.md for configuration."
    if [ "$NON_INTERACTIVE" = false ]; then
        read -p "Continue anyway? (y/n) " -n 1 -r
        echo ""
        if [[ ! $REPLY =~ ^[Yy]$ ]]; then
            exit 0
        fi
    else
        print_info "Non-interactive mode: Continuing anyway..."
    fi
fi

echo ""
echo -e "${BLUE}Step 2: Installing Dependencies${NC}"
echo "----------------------------------------"

# Install dependencies for shared packages
print_info "Installing shared package dependencies..."
for package in shared_models shared_services shared_utils shared_widgets; do
    if [ -d "packages/$package" ]; then
        cd "packages/$package"
        flutter pub get > /dev/null 2>&1
        print_status "Installed dependencies for $package"
        cd "$PROJECT_ROOT"
    fi
done

# Install dependencies for apps
print_info "Installing app dependencies..."
for app in customer_app driver_app restaurant_app; do
    if [ -d "apps/$app" ]; then
        cd "apps/$app"
        flutter pub get > /dev/null 2>&1
        print_status "Installed dependencies for $app"
        cd "$PROJECT_ROOT"
    fi
done

echo ""
echo -e "${BLUE}Step 3: Building Android Apps${NC}"
echo "----------------------------------------"

# Clean builds
print_info "Cleaning previous builds..."
for app in customer_app driver_app restaurant_app; do
    if [ -d "apps/$app" ]; then
        cd "apps/$app"
        flutter clean > /dev/null 2>&1
        cd "$PROJECT_ROOT"
    fi
done
print_status "Clean completed"

# Build Android AABs
BUILD_SUCCESS=true
for app in customer_app driver_app restaurant_app; do
    if [ -d "apps/$app" ]; then
        echo ""
        print_info "Building $app (AAB)..."
        cd "apps/$app"
        
        if flutter build appbundle --release 2>&1 | tee /tmp/build_${app}.log; then
            AAB_PATH="build/app/outputs/bundle/release/app-release.aab"
            if [ -f "$AAB_PATH" ]; then
                AAB_SIZE=$(du -h "$AAB_PATH" | cut -f1)
                print_status "$app AAB built successfully ($AAB_SIZE)"
                print_info "  Location: $PWD/$AAB_PATH"
            else
                print_error "$app AAB not found after build"
                BUILD_SUCCESS=false
            fi
        else
            print_error "$app build failed. Check logs above."
            BUILD_SUCCESS=false
        fi
        
        cd "$PROJECT_ROOT"
    fi
done

if [ "$BUILD_SUCCESS" = false ]; then
    print_error "Some builds failed. Please check the errors above."
    exit 1
fi

echo ""
echo -e "${BLUE}Step 4: Building Android APKs (for testing)${NC}"
echo "----------------------------------------"

# Build APKs for testing
for app in customer_app driver_app restaurant_app; do
    if [ -d "apps/$app" ]; then
        print_info "Building $app (APK)..."
        cd "apps/$app"
        
        if flutter build apk --release > /dev/null 2>&1; then
            APK_PATH="build/app/outputs/flutter-apk/app-release.apk"
            if [ -f "$APK_PATH" ]; then
                APK_SIZE=$(du -h "$APK_PATH" | cut -f1)
                print_status "$app APK built successfully ($APK_SIZE)"
            fi
        fi
        
        cd "$PROJECT_ROOT"
    fi
done

echo ""
echo -e "${BLUE}Step 5: Firebase Deployment${NC}"
echo "----------------------------------------"

if [ "$FIREBASE_AVAILABLE" = true ]; then
    # Check if logged in
    if firebase projects:list > /dev/null 2>&1; then
        print_status "Firebase CLI authenticated"
        
        # Deploy Firestore rules
        if [ -f "firestore.rules" ]; then
            print_info "Deploying Firestore rules..."
            if firebase deploy --only firestore:rules > /dev/null 2>&1; then
                print_status "Firestore rules deployed"
            else
                print_warning "Firestore rules deployment failed"
            fi
        fi
        
        # Deploy Storage rules
        if [ -f "storage.rules" ]; then
            print_info "Deploying Storage rules..."
            if firebase deploy --only storage > /dev/null 2>&1; then
                print_status "Storage rules deployed"
            else
                print_warning "Storage rules deployment failed"
            fi
        fi
        
        # Deploy Firestore indexes
        if [ -f "firestore.indexes.json" ]; then
            print_info "Deploying Firestore indexes..."
            if firebase deploy --only firestore:indexes > /dev/null 2>&1; then
                print_status "Firestore indexes deployed"
            else
                print_warning "Firestore indexes deployment failed"
            fi
        fi
    else
        print_warning "Firebase CLI not authenticated. Run 'firebase login' first."
    fi
else
    print_warning "Firebase CLI not available. Skipping Firebase deployment."
fi

echo ""
echo -e "${BLUE}Step 6: Deployment Summary${NC}"
echo "========================================"
echo ""

# Summary
print_status "Build Summary:"
echo ""
echo "Android AABs (for Google Play Store):"
for app in customer_app driver_app restaurant_app; do
    AAB_PATH="apps/$app/build/app/outputs/bundle/release/app-release.aab"
    if [ -f "$AAB_PATH" ]; then
        AAB_SIZE=$(du -h "$AAB_PATH" | cut -f1)
        echo "  ✓ $app: $AAB_PATH ($AAB_SIZE)"
    fi
done

echo ""
echo "Android APKs (for testing):"
for app in customer_app driver_app restaurant_app; do
    APK_PATH="apps/$app/build/app/outputs/flutter-apk/app-release.apk"
    if [ -f "$APK_PATH" ]; then
        APK_SIZE=$(du -h "$APK_PATH" | cut -f1)
        echo "  ✓ $app: $APK_PATH ($APK_SIZE)"
    fi
done

echo ""
echo -e "${YELLOW}Next Steps (Manual):${NC}"
echo ""
echo "1. ${BLUE}Google Play Store:${NC}"
echo "   - Go to https://play.google.com/console"
echo "   - Upload AAB files from the paths above"
echo "   - Complete store listings (screenshots, descriptions)"
echo "   - Submit for review"
echo ""
echo "2. ${BLUE}iOS App Store (requires macOS):${NC}"
echo "   - Run: ./scripts/build-all-ios.sh"
echo "   - Open each app in Xcode"
echo "   - Archive and upload to App Store Connect"
echo ""
echo "3. ${BLUE}Verify Deployment:${NC}"
echo "   - Test all apps on physical devices"
echo "   - Verify API keys are production keys"
echo "   - Test payment flow"
echo "   - Test push notifications"
echo ""
echo "4. ${BLUE}Monitoring:${NC}"
echo "   - Set up Firebase Crashlytics"
echo "   - Monitor Google Play Console metrics"
echo "   - Monitor App Store Connect metrics"
echo ""

print_status "Automated deployment steps completed!"
echo ""
print_info "See DEPLOYMENT_GUIDE.md for detailed instructions."

