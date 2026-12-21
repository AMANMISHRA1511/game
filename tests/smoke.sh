#!/usr/bin/env sh
set -eu
cd "$(dirname "$0")/.."
godot --headless --path . -- --test
