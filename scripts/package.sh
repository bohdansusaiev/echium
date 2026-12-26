#!/bin/bash
#
# Builds a release Fonola.app bundle (Dock identity, bundle id io.github.bohdansusaiev.echium) into dist/.
# Usage: scripts/package.sh [--debug | --e2e] [--intel] [--open]
#   --debug  a debug build instead, dist/fonola-dev.app (io.github.bohdansusaiev.echium.dev), with the dev harness MCP
#            server on 127.0.0.1:47811
#   --e2e    the debug build scripts/e2e.sh tests, dist/fonola-e2e.app (io.github.bohdansusaiev.echium.e2e): it only opens for them
#   --intel  the app for Intel Macs (x86_64) instead of Apple silicon; runs here under Rosetta. Releases
#            ship one app for each (release.yml), not one universal app twice the size.
#
set -euo pipefail
cd "$(dirname "$0")/.."

DIST="dist"

CONFIG=release
APP_NAME="Fonola"
OPEN=false
ARCH=arm64          # the app's architecture
BUILD_ARCHS=""      # what swift build makes: a debug build only the app's (this Mac's, or --intel)
for arg in "$@"; do
    case "$arg" in
        # A debug build is an app of its own (below): its bundle, executable and name.
        --debug) CONFIG=debug; APP_NAME="fonola-dev" ;;
        --e2e) CONFIG=debug; APP_NAME="fonola-e2e" ;;
        --open) OPEN=true ;;
        --intel) ARCH=x86_64; BUILD_ARCHS="--arch x86_64" ;;
        *) echo "unknown option $arg" >&2; exit 1 ;;
    esac
done
APP="$DIST/$APP_NAME.app"

echo "▸ Building ${CONFIG}…"
# SwiftPM links through clang with --sysroot, which leaves clang without the SDK's version, so the binary
# records the deployment target (15.0) as its SDK and macOS 26 lays the window out as an old app's: the
# window's buttons above the toolbar's line. -isysroot gives clang the SDK, and the binary its version.
SDK="$(xcrun --sdk macosx --show-sdk-path)"
# A release builds both architectures at once: in parallel, in about the time of one (each module compiles
# as one job, leaving cores idle), and the app takes its own slice. So release.yml's second run, --intel,
# only assembles.
[ "$CONFIG" = release ] && BUILD_ARCHS="--arch arm64 --arch x86_64"
# shellcheck disable=SC2086   # BUILD_ARCHS is a list of flags, split on purpose
swift build -c "$CONFIG" $BUILD_ARCHS -Xswiftc -Xclang-linker -Xswiftc -isysroot -Xswiftc -Xclang-linker -Xswiftc "$SDK"
# shellcheck disable=SC2086
RELEASE_DIR="$(swift build -c "$CONFIG" $BUILD_ARCHS --show-bin-path)"
# A binary's $ARCH slice, from a universal binary or a single one. ditto --arch writes nothing, and still
# succeeds, when the binary hasn't got it: hence the check.
slice() { ditto --arch "$ARCH" "$1" "$2" && [ -f "$2" ] || { echo "$1 has no $ARCH" >&2; exit 1; }; }

echo "▸ Assembling $APP_NAME.app…"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

slice "$RELEASE_DIR/Fonola" "$APP/Contents/MacOS/$APP_NAME"
cp "Packaging/Info.plist"   "$APP/Contents/Info.plist"
# The icon (Assets/AppIcon). Assets.car has it in layers, for macOS 26 to draw light, dark, clear and
# tinted; it takes Xcode's actool, without which macOS shows the plain one, AppIcon.icns, as macOS 15 always does.
ICONS="Assets/AppIcon"
cp "$ICONS/AppIcon.icns" "$APP/Contents/Resources/"
/usr/libexec/PlistBuddy -c "Add :CFBundleIconFile string AppIcon" "$APP/Contents/Info.plist"
if xcrun --find actool >/dev/null 2>&1; then
    COMPILED="$(mktemp -d)"
    xcrun actool "$PWD/$ICONS/AppIcon.icon" "$PWD/$ICONS/Accent.xcassets" --compile "$COMPILED" --accent-color AccentColor \
        --platform macosx --minimum-deployment-target 15.0 \
        --app-icon AppIcon --output-partial-info-plist "$COMPILED/icon.plist" >/dev/null
    cp "$COMPILED/Assets.car" "$APP/Contents/Resources/"
    /usr/libexec/PlistBuddy -c "Add :CFBundleIconName string AppIcon" "$APP/Contents/Info.plist"
    /usr/libexec/PlistBuddy -c "Add :NSAccentColorName string AccentColor" "$APP/Contents/Info.plist"   # ours, for AppKit
else
    echo "▸ No layered icon (that needs Xcode)." >&2
fi
# What the Dock's moving icon is made of (DockNotes.swift): its ground, and the icon to cut the notes from.
for look in light dark; do
    cp "$ICONS/dock-$look.png" "$APP/Contents/Resources/DockIcon-$look.png"
    cp "$ICONS/dock-$look-notes.png" "$APP/Contents/Resources/DockIcon-$look-notes.png"
done
printf 'APPL????' > "$APP/Contents/PkgInfo"

# SwiftPM resource bundles (YTMKit's challenge solver JS, etc.) go in Contents/Resources, the signed
# app-bundle resource area.
for bundle in "$RELEASE_DIR"/Fonola_*.bundle; do   # its own: what a target of an older name left there stays out
    [ -e "$bundle" ] || continue
    [[ "$bundle" == *Tests.bundle ]] && continue   # test fixtures, there when tests were built alongside
    cp -R "$bundle" "$APP/Contents/Resources/"
done
# The app looks for them there (ChallengeSolver.resources); without them it can't play.
[ -d "$APP/Contents/Resources/Fonola_YTMKit.bundle" ] || { echo "YTMKit's resources are missing" >&2; exit 1; }

# The desktop widgets: an app extension, the FonolaWidgets binary with its own Info.plist and sandbox.
WIDGETS="$APP/Contents/PlugIns/FonolaWidgets.appex"
mkdir -p "$WIDGETS/Contents/MacOS" "$WIDGETS/Contents/Resources"
slice "$RELEASE_DIR/FonolaWidgets" "$WIDGETS/Contents/MacOS/FonolaWidgets"
cp "Packaging/Widgets-Info.plist" "$WIDGETS/Contents/Info.plist"

# The widgets' buttons are App Intents (Sources/WidgetShared, linked into both binaries). The system
# finds them through Metadata.appintents, which Xcode's build makes and SwiftPM's doesn't, so: compile
# WidgetShared once more for its compile-time values, run Xcode's extractor on them, and give both
# bundles the result. Without Xcode (Command Line Tools only) the widgets show, but their buttons do nothing.
if PROCESSOR="$(xcrun --find appintentsmetadataprocessor 2>/dev/null)"; then
    echo "▸ Extracting App Intents metadata…"
    META="$(mktemp -d)"
    # The protocols Xcode gathers values for (its SWIFT_EMIT_CONST_VALUE_PROTOCOLS).
    echo '["AppIntent", "EntityQuery", "AppEntity", "TransientEntity", "AppEnum", "AppShortcutProviding",
           "AppShortcutsProvider", "AnyResolverProviding", "AppIntentsPackage", "DynamicOptionsProvider",
           "_IntentValueRepresentable", "_AssistantIntentsProvider", "_GenerativeFunctionExtractable",
           "IntentValueQuery", "Resolver"]' > "$META/protocols.json"
    ls "$PWD"/Sources/WidgetShared/*.swift > "$META/sources"
    xcrun swiftc -emit-module -emit-module-path "$META/WidgetShared.swiftmodule" -wmo -parse-as-library \
        -swift-version 6 -module-name WidgetShared -target arm64-apple-macos15.0 \
        -emit-const-values-path "$META/WidgetShared.swiftconstvalues" \
        -Xfrontend -const-gather-protocols-file -Xfrontend "$META/protocols.json" Sources/WidgetShared/*.swift
    echo "$META/WidgetShared.swiftconstvalues" > "$META/constvalues"
    : > "$META/none"
    "$PROCESSOR" --toolchain-dir "$(dirname "$(dirname "$(dirname "$PROCESSOR")")")" \
        --module-name WidgetShared --sdk-root "$(xcrun --sdk macosx --show-sdk-path)" \
        --xcode-version "$(xcodebuild -version | awk '/Build version/ {print $3}')" \
        --platform-family macOS --deployment-target 15.0 --target-triple arm64-apple-macos15.0 \
        --source-file-list "$META/sources" --swift-const-vals-list "$META/constvalues" \
        --metadata-file-list "$META/none" --static-metadata-file-list "$META/none" \
        --compile-time-extraction --deployment-aware-processing --no-app-shortcuts-localization \
        --force --output "$META/out" 2>&1 | sed 's/^/    /'
    [ -d "$META/out/Metadata.appintents" ] || { echo "App Intents metadata is missing" >&2; exit 1; }
    cp -R "$META/out/Metadata.appintents" "$APP/Contents/Resources/"
    cp -R "$META/out/Metadata.appintents" "$WIDGETS/Contents/Resources/"
else
    echo "▸ No App Intents metadata (that needs Xcode): the widgets' buttons won't work." >&2
fi

# The updater, an XPC service outside the sandbox: only with a key that releases are signed with, in
# Updater-Info.plist or, to try it, FONOLA_RELEASE_KEY. Until there is one, no app has it.
UPDATER=""
RELEASE_KEY="${FONOLA_RELEASE_KEY:-$(/usr/libexec/PlistBuddy -c "Print :FonolaReleaseKey" Packaging/Updater-Info.plist)}"
if [ -n "$RELEASE_KEY" ]; then
    UPDATER="$APP/Contents/XPCServices/FonolaUpdater.xpc"
    mkdir -p "$UPDATER/Contents/MacOS"
    slice "$RELEASE_DIR/FonolaUpdater" "$UPDATER/Contents/MacOS/FonolaUpdater"
    cp "Packaging/Updater-Info.plist" "$UPDATER/Contents/Info.plist"
    /usr/libexec/PlistBuddy -c "Set :FonolaReleaseKey $RELEASE_KEY" "$UPDATER/Contents/Info.plist"
fi

# Strip only the packaged release copies, after metadata extraction and before signing.
if [ "$CONFIG" = release ]; then
    xcrun strip -S -x "$APP/Contents/MacOS/$APP_NAME" "$WIDGETS/Contents/MacOS/FonolaWidgets" \
        ${UPDATER:+"$UPDATER/Contents/MacOS/FonolaUpdater"}
fi

# Packaging/Info.plist says the version; the release workflow passes its tag's.
if [ -n "${VERSION:-}" ]; then
    echo "▸ Stamping version ${VERSION}…"
    /usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString ${VERSION}" "$APP/Contents/Info.plist"
    /usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString ${VERSION}" "$WIDGETS/Contents/Info.plist"
    [ -z "$UPDATER" ] ||
        /usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString ${VERSION}" "$UPDATER/Contents/Info.plist"
fi

# A debug build is an app of its own, fonola-dev (or fonola-e2e). Under the released id it would be the installed Fonola
# to macOS: the two would share, and fight over, the widgets, the notifications and the settings. Its
# widgets read Widgets Dev (WidgetSnapshot.folder), and its update checker is off (UpdateChecker).
ENTITLEMENTS=Packaging/Widgets.entitlements
if [ "$CONFIG" = debug ]; then
    BUNDLE_ID="io.github.bohdansusaiev.echium.${APP_NAME#fonola-}"
    echo "▸ Naming it $APP_NAME ($BUNDLE_ID)…"
    /usr/libexec/PlistBuddy -c "Set :CFBundleIdentifier $BUNDLE_ID" -c "Set :CFBundleExecutable $APP_NAME" \
        -c "Set :CFBundleName $APP_NAME" -c "Set :CFBundleDisplayName $APP_NAME" "$APP/Contents/Info.plist"
    /usr/libexec/PlistBuddy -c "Set :CFBundleIdentifier $BUNDLE_ID.widgets" \
        -c "Set :CFBundleDisplayName $APP_NAME" "$WIDGETS/Contents/Info.plist"
    [ -z "$UPDATER" ] ||
        /usr/libexec/PlistBuddy -c "Set :CFBundleIdentifier $BUNDLE_ID.updater" "$UPDATER/Contents/Info.plist"
    ENTITLEMENTS="$(mktemp)"
    sed 's|Echium/Widgets/|Echium/Widgets Dev/|' Packaging/Widgets.entitlements > "$ENTITLEMENTS"
fi

# The Keychain ties the saved session to the signing team: an Apple Development certificate (free
# with an Apple ID, made in Xcode › Settings › Accounts) keeps it the same app from build to build,
# so it stops asking after every rebuild. Without a team, it's tied to the exact build. Failing that,
# a self-signed "Fonola Development" identity; then ad hoc (CI, a fresh Mac). FONOLA_SIGN_IDENTITY overrides.
APPLE_DEV="$(security find-identity -v -p codesigning 2>/dev/null | awk -F'"' '/Apple Development/ {print $2; exit}')"
IDENTITY="${FONOLA_SIGN_IDENTITY:-${APPLE_DEV:-Fonola Development}}"
if security find-certificate -c "$IDENTITY" >/dev/null 2>&1; then
    echo "▸ Code signing (${IDENTITY})…"
else
    echo "▸ Code signing (ad-hoc)…"
    IDENTITY=-
fi
# Inside out: the updater (no entitlements, so no sandbox) and the widget extension (sandboxed, as macOS requires of one)
# first, then the app that seals them.
[ -z "$UPDATER" ] || codesign --force --sign "$IDENTITY" --options runtime "$UPDATER"
if [ "$APP_NAME" = fonola-e2e ]; then
    rm -r "$APP/Contents/PlugIns"   # no widgets: macOS would keep a container for them in ~/Library after the tests
    # Never in front, in the Dock or in the menu bar: the person at this Mac goes on with what they're doing.
    /usr/libexec/PlistBuddy -c "Add :LSBackgroundOnly bool true" "$APP/Contents/Info.plist"
else
    codesign --force --sign "$IDENTITY" --options runtime --entitlements "$ENTITLEMENTS" "$WIDGETS"
fi
# The hardened runtime: no other program puts code in Fonola or reads its memory. A debug build lets tools in (sample, lldb).
APP_ENTITLEMENTS=Packaging/App.entitlements
if [ "$CONFIG" = debug ]; then
    APP_ENTITLEMENTS="$(mktemp)"
    cp Packaging/App.entitlements "$APP_ENTITLEMENTS"
    /usr/libexec/PlistBuddy -c "Add :com.apple.security.get-task-allow bool true" "$APP_ENTITLEMENTS"
    if [ "$APP_NAME" = fonola-e2e ]; then
        # In the sandbox as released, and let into the folder the tests give it for a home.
        KEY=com.apple.security.temporary-exception.files.absolute-path.read-write
        /usr/libexec/PlistBuddy -c "Add :$KEY array" \
            -c "Add :$KEY:0 string $(cd "$(getconf DARWIN_USER_TEMP_DIR)" && pwd -P)/" "$APP_ENTITLEMENTS"
    else   # fonola-dev names the functions in a hang with atos, which the sandbox wouldn't run
        /usr/libexec/PlistBuddy -c "Delete :com.apple.security.app-sandbox" "$APP_ENTITLEMENTS"
    fi
fi
codesign --force --sign "$IDENTITY" --options runtime --entitlements "$APP_ENTITLEMENTS" "$APP"

echo "▸ Verifying signature…"
codesign --verify --strict "$APP"

echo "✓ Built $APP"
codesign -dv "$APP" 2>&1 | sed 's/^/    /' || true

if $OPEN; then
    echo "▸ Launching…"
    open "$APP"
fi
