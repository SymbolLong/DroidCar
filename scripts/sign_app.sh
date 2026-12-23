#!/bin/bash
# Sign DroidCar.app for distribution.
#
#   scripts/sign_app.sh DroidCar.app "Developer ID Application: ..."   # hardened runtime + timestamp
#   scripts/sign_app.sh DroidCar.app -                                  # ad-hoc (local builds)
set -euo pipefail

APP="${1:?usage: sign_app.sh <DroidCar.app> <identity|->}"
IDENTITY="${2:?usage: sign_app.sh <DroidCar.app> <identity|->}"
ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
ENTITLEMENTS="$ROOT_DIR/MacHost/SideScreen.entitlements"

FLAGS=(--force --options runtime)
if [ "$IDENTITY" != "-" ]; then
  FLAGS+=(--timestamp)
fi

codesign "${FLAGS[@]}" --sign "$IDENTITY" --entitlements "$ENTITLEMENTS" "$APP"
codesign --verify --strict --verbose=2 "$APP"
