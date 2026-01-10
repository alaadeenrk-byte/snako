#!/bin/bash
# Install all dependencies for the project

set -e

echo "Installing dependencies for Food Delivery System..."
echo ""

# Colors
GREEN='\033[0;32m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$PROJECT_ROOT"

# Install shared packages
echo -e "${BLUE}Installing shared package dependencies...${NC}"
for package in shared_models shared_services shared_utils shared_widgets; do
    if [ -d "packages/$package" ]; then
        echo "  Installing $package..."
        cd "packages/$package"
        flutter pub get
        cd "$PROJECT_ROOT"
        echo -e "${GREEN}✓${NC} $package installed"
    fi
done

echo ""

# Install app dependencies
echo -e "${BLUE}Installing app dependencies...${NC}"
for app in customer_app driver_app restaurant_app; do
    if [ -d "apps/$app" ]; then
        echo "  Installing $app..."
        cd "apps/$app"
        flutter pub get
        cd "$PROJECT_ROOT"
        echo -e "${GREEN}✓${NC} $app installed"
    fi
done

echo ""
echo -e "${GREEN}All dependencies installed successfully!${NC}"
echo ""
echo "Next steps:"
echo "  1. Configure API keys (see README.md)"
echo "  2. Set up Firebase (see README.md)"
echo "  3. Run the apps: cd apps/customer_app && flutter run"

