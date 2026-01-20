#!/bin/bash
# Build script for LyricBar

set -e

echo "Building LyricBar..."

# Standard build (MediaRemote is loaded dynamically at runtime)
swift build

echo "Build completed successfully!"
echo ""
echo "To run the app:"
echo "  .build/debug/LyricBar"
