#!/bin/bash
# Builds for the simulator and installs on DEVICE.  tool/go.sh DEVICE
flutter build ios --simulator --debug 2>&1 | grep -E "rror|✓" | head -20
xcrun simctl install "$1" build/ios/iphonesimulator/Runner.app
