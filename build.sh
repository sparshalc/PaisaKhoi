#!/bin/bash
# Builds PaisaKhoi without needing an Xcode project.
#
#   ./build.sh           build "build/PaisaKhoi.app"
#   ./build.sh run       build, then open it
#   ./build.sh install   build, copy to /Applications, then open it
#   ./build.sh test      run the unit tests
#   ./build.sh icon      redraw Resources/AppIcon.icns
set -eo pipefail
cd "$(dirname "$0")"

app="build/PaisaKhoi.app"
clt=/Library/Developer/CommandLineTools

# Xcode can be selected but unusable, e.g. before its license is accepted.
# Fall back to the Command Line Tools for this build only.
if [[ -z "$DEVELOPER_DIR" && -d "$clt" ]] && ! swift --version >/dev/null 2>&1; then
    echo "note: the selected Xcode isn't ready to use; building with the Command Line Tools" >&2
    export DEVELOPER_DIR="$clt"
fi

# From the macOS 27 SDK on, SwiftUI's @State is a macro whose compiler plugin
# ships only with Xcode. The Command Line Tools also include the macOS 26 SDK,
# which doesn't need it.
test_flags=()
if [[ "${DEVELOPER_DIR:-$(xcode-select -p)}" == "$clt" ]]; then
    if [[ -z "$SDKROOT" && -d "$clt/SDKs/MacOSX26.sdk" ]]; then
        export SDKROOT="$clt/SDKs/MacOSX26.sdk"
    fi
    test_flags=(--disable-xctest -Xswiftc -plugin-path -Xswiftc "$clt/usr/lib/swift/host/plugins/testing")
fi

build() {
    swift build -c release --product PaisaKhoi
    local bin
    bin=$(swift build -c release --show-bin-path)
    rm -rf "$app"
    mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
    cp "$bin/PaisaKhoi" "$app/Contents/MacOS/"
    cp Resources/Info.plist "$app/Contents/"
    cp Resources/AppIcon.icns "$app/Contents/Resources/"
    codesign --force --sign - "$app"
    echo "Built $app"
}

quit_running() {
    if pkill -x PaisaKhoi; then sleep 1; fi
}

case "${1:-build}" in
    build)
        build
        ;;
    run)
        build
        quit_running
        open "$app"
        ;;
    install)
        build
        quit_running
        rm -rf "/Applications/PaisaKhoi.app"
        cp -R "$app" /Applications/
        open "/Applications/PaisaKhoi.app"
        ;;
    test)
        swift test "${test_flags[@]}"
        ;;
    icon)
        swift Scripts/make-icon.swift build/AppIcon.iconset
        iconutil -c icns build/AppIcon.iconset -o Resources/AppIcon.icns
        ;;
    *)
        sed -n '4,8p' "$0"
        exit 1
        ;;
esac
