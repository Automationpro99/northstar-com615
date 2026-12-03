#!/usr/bin/env bash
# Makes macOS save screenshots straight into evidence/, so Claude can read them from this folder.
# Undo later with:  defaults delete com.apple.screencapture location; killall SystemUIServer
cd "$(dirname "$0")"
mkdir -p evidence
defaults write com.apple.screencapture location "$(pwd)/evidence"
killall SystemUIServer 2>/dev/null
echo "Screenshots now save to $(pwd)/evidence"
