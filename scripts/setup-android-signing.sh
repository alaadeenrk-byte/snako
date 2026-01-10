#!/bin/bash
# Setup Android signing for all apps

set -e  # Exit on error

echo "Setting up Android signing..."
echo ""

# Check if keytool is available
if ! command -v keytool &> /dev/null; then
    echo "Error: keytool not found. Please install Java JDK."
    exit 1
fi

KEYSTORE_DIR="$HOME/android-keystores"
mkdir -p "$KEYSTORE_DIR"

echo "This script will generate keystores for all three apps."
echo "   You'll be prompted for passwords - keep them secure!"
echo ""

# Customer App
echo "Generating keystore for Customer App..."
read -sp "Enter password for customer-app keystore: " CUSTOMER_PASS
echo ""
read -sp "Confirm password: " CUSTOMER_PASS_CONFIRM
echo ""

if [ "$CUSTOMER_PASS" != "$CUSTOMER_PASS_CONFIRM" ]; then
    echo "Passwords don't match!"
    exit 1
fi

keytool -genkey -v -keystore "$KEYSTORE_DIR/customer-app-key.jks" \
    -keyalg RSA -keysize 2048 -validity 10000 \
    -alias customer-app \
    -storepass "$CUSTOMER_PASS" \
    -keypass "$CUSTOMER_PASS" \
    -dname "CN=Food Delivery Customer, OU=Mobile, O=Food Delivery, L=City, ST=State, C=US"

echo "  Customer App keystore created!"
echo ""

# Driver App
echo "Generating keystore for Driver App..."
read -sp "Enter password for driver-app keystore: " DRIVER_PASS
echo ""
read -sp "Confirm password: " DRIVER_PASS_CONFIRM
echo ""

if [ "$DRIVER_PASS" != "$DRIVER_PASS_CONFIRM" ]; then
    echo "Passwords don't match!"
    exit 1
fi

keytool -genkey -v -keystore "$KEYSTORE_DIR/driver-app-key.jks" \
    -keyalg RSA -keysize 2048 -validity 10000 \
    -alias driver-app \
    -storepass "$DRIVER_PASS" \
    -keypass "$DRIVER_PASS" \
    -dname "CN=Food Delivery Driver, OU=Mobile, O=Food Delivery, L=City, ST=State, C=US"

echo "  Driver App keystore created!"
echo ""

# Restaurant App
echo "Generating keystore for Restaurant App..."
read -sp "Enter password for restaurant-app keystore: " RESTAURANT_PASS
echo ""
read -sp "Confirm password: " RESTAURANT_PASS_CONFIRM
echo ""

if [ "$RESTAURANT_PASS" != "$RESTAURANT_PASS_CONFIRM" ]; then
    echo "Passwords don't match!"
    exit 1
fi

keytool -genkey -v -keystore "$KEYSTORE_DIR/restaurant-app-key.jks" \
    -keyalg RSA -keysize 2048 -validity 10000 \
    -alias restaurant-app \
    -storepass "$RESTAURANT_PASS" \
    -keypass "$RESTAURANT_PASS" \
    -dname "CN=Food Delivery Restaurant, OU=Mobile, O=Food Delivery, L=City, ST=State, C=US"

echo "  Restaurant App keystore created!"
echo ""

# Create key.properties files
echo "Creating key.properties files..."

# Customer App
cat > apps/customer_app/android/key.properties << EOF
storePassword=$CUSTOMER_PASS
keyPassword=$CUSTOMER_PASS
keyAlias=customer-app
storeFile=$KEYSTORE_DIR/customer-app-key.jks
EOF

# Driver App
cat > apps/driver_app/android/key.properties << EOF
storePassword=$DRIVER_PASS
keyPassword=$DRIVER_PASS
keyAlias=driver-app
storeFile=$KEYSTORE_DIR/driver-app-key.jks
EOF

# Restaurant App
cat > apps/restaurant_app/android/key.properties << EOF
storePassword=$RESTAURANT_PASS
keyPassword=$RESTAURANT_PASS
keyAlias=restaurant-app
storeFile=$KEYSTORE_DIR/restaurant-app-key.jks
EOF

echo "  key.properties files created!"
echo ""

# Update .gitignore
if ! grep -q "key.properties" .gitignore 2>/dev/null; then
    echo "" >> .gitignore
    echo "# Android signing keys" >> .gitignore
    echo "**/android/key.properties" >> .gitignore
    echo "*.jks" >> .gitignore
    echo "android-keystores/" >> .gitignore
    echo "  Updated .gitignore"
fi

echo ""
echo "Android signing setup complete!"
echo ""
echo "IMPORTANT:"
echo "  1. Backup keystores: $KEYSTORE_DIR"
echo "  2. Store passwords securely (password manager)"
echo "  3. Never commit keystores or key.properties to git"
echo "  4. Next: Update build.gradle.kts files (see DEPLOYMENT_GUIDE.md)"
echo ""





