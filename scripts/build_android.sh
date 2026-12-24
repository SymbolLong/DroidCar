#!/bin/bash
set -e

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"

echo "🔨 Building DroidCar (安航) Android Client..."
cd "$ROOT_DIR/AndroidClient"

# Prefer an existing JDK 17+ JAVA_HOME, then SDKMAN JDK 17, then Android Studio JBR.
if [ -z "${JAVA_HOME:-}" ] || ! "$JAVA_HOME/bin/java" -version 2>&1 | grep -qE 'version "(17|18|19|20|21)'; then
    for candidate in \
        "$HOME"/.sdkman/candidates/java/17* \
        "$HOME"/.sdkman/candidates/java/21* \
        "/Applications/Android Studio.app/Contents/jbr/Contents/Home" \
        "/opt/homebrew/opt/openjdk@17/libexec/openjdk.jdk/Contents/Home"; do
        if [ -d "$candidate" ] && [ -x "$candidate/bin/java" ]; then
            export JAVA_HOME="$candidate"
            break
        fi
    done
fi

if [ -z "${JAVA_HOME:-}" ] || [ ! -x "$JAVA_HOME/bin/java" ]; then
    echo "❌ JDK 17+ not found. Please set JAVA_HOME to a JDK 17 installation."
    exit 1
fi

if [ -z "${ANDROID_HOME:-}" ]; then
    for sdk in "$HOME/Library/Android/sdk" "/opt/homebrew/share/android-commandlinetools"; do
        if [ -d "$sdk" ]; then
            export ANDROID_HOME="$sdk"
            export ANDROID_SDK_ROOT="$sdk"
            break
        fi
    done
fi

if [ -z "${SIDESCREEN_KEYSTORE_PATH:-}" ]; then
    for env_file in \
        "$ROOT_DIR/../keystores/droidcar-release.env" \
        "$HOME/.keystores/droidcar-release.env"; do
        if [ -f "$env_file" ]; then
            # shellcheck disable=SC1090
            source "$env_file"
            echo "Using local release keystore: $SIDESCREEN_KEYSTORE_PATH"
            break
        fi
    done
fi

echo "Using JAVA_HOME=$JAVA_HOME"
[ -n "${ANDROID_HOME:-}" ] && echo "Using ANDROID_HOME=$ANDROID_HOME"

if [ "$#" -gt 0 ]; then
    ./gradlew "$@"
else
    ./gradlew assembleDebug
    echo ""
    echo "✅ Build successful!"
    echo ""
    echo "📦 APK: $ROOT_DIR/AndroidClient/app/build/outputs/apk/debug/app-debug.apk"
    echo ""
    echo "To install on device:"
    echo "  adb install -r $ROOT_DIR/AndroidClient/app/build/outputs/apk/debug/app-debug.apk"
fi
