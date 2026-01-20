#!/bin/bash
# Build script for LyricBar with MediaRemote framework support

set -e

echo "Building LyricBar with MediaRemote framework..."

# Add MediaRemote framework path
export FRAMEWORK_SEARCH_PATHS="/System/Library/PrivateFrameworks"

# Build
swift build -Xlinker -F -Xlinker $FRAMEWORK_SEARCH_PATHS

echo "Build completed successfully!"
echo ""
echo "To run the app:"
echo "  .build/debug/LyricBar"
