#!/usr/bin/env bash
# An Ooidget app in Swift on Linux and macOS: the host library (ooidget-native's app, CMake), the app's UI bundle
# (UI/src), then the Swift app (SwiftPM), which finds the library through pkg-config.
#   build.sh --name <Name> --id <id> [options] [action]
# --name        the app's name, as people read it
# --id          its name in files: the Swift executable product, the bundle (UI/<id>.bundle.json), the icon
#               (UI/assets/icon/<id>.svg), the desktop entry, and so the window's Wayland app id
# --icon        the icon's SVG, installed under the id's name; default: UI/assets/icon/<id>.svg
# --dir         the app's folder (Package.swift, UI); default: the current one
# --host        a CMake project of the app's own that includes cmake/OoidgetHost.cmake, built in its build/ folder and
#               its tests run by `test`; default: the host alone, built in .build/ooidget-host
# --driver      build ooidget_app_drive too, for the app's input tests (HostDrive); an app's own --host project decides
#               that itself (OOIDGET_APP_TESTS)
# --types <file.swift>=<component>[,<component>...]   Swift types of those components' interfaces (a <Name>State and a
#               <Name>Command each, tools/swift-types.mjs), written there before every build; may be given again
# --generic-name, --comment, --categories   the desktop entry's (install)
# Actions:
#   (none)              build everything (release)
#   test                and run every test: the UI's modules' (node: UI/tools/*.test.mjs), the --host project's (ctest)
#                       and Swift's (swift test) - headless, no window
#   snapshot <folder>   and run the app with --snapshot <folder>: its screens drawn offscreen into PNGs
#   run                 and start the app
#   install             and, on Linux, add the app to the desktop's apps for this user (its icon and launcher)
#   swift <build|run|test> ...  build the host and the bundle, then that swift command, set up to find the library
# OOIDGET_CORE_DIR, OOIDGET_NATIVE_DIR: other checkouts of the two for the built-in host's first configuration.
set -euo pipefail

kit="$(cd "$(dirname "$0")" && pwd)"
usage() { echo "build.sh: $1 (see the head of $kit/build.sh)" >&2; exit 2; }

name="" id="" dir="." host="" icon="" driver="" generic_name="" comment="" categories="Utility;" types=()
while [[ "${1:-}" == --* ]]; do
    option="$1"
    shift
    if [ "$option" = --driver ]; then driver=ON; continue; fi
    [ $# -gt 0 ] || usage "$option needs a value"
    case "$option" in
        --name) name="$1" ;;
        --id) id="$1" ;;
        --dir) dir="$1" ;;
        --host) host="$1" ;;
        --icon) icon="$1" ;;
        --generic-name) generic_name="$1" ;;
        --comment) comment="$1" ;;
        --categories) categories="$1" ;;
        --types)
            [[ "$1" == ?*=?* ]] || usage "--types takes <file.swift>=<component>[,<component>...]"
            types+=("$1") ;;
        *) usage "unknown option $option" ;;
    esac
    shift
done
[ -n "$name" ] || usage "--name is missing"
[[ "$id" =~ ^[A-Za-z0-9][A-Za-z0-9._-]*$ ]] || usage "--id is missing, or not letters, digits, '.', '_' and '-'"
action="${1:-}"
[ $# -eq 0 ] || shift
case "$action" in
    "" | test | run | install) [ $# -eq 0 ] || usage "'$action' takes nothing after it" ;;
    snapshot) [ $# -eq 1 ] && [ -n "$1" ] || usage "snapshot takes a folder" ;;
    swift) [[ "${1:-}" =~ ^(build|run|test)$ ]] || usage "swift takes build, run or test" ;;
    *) usage "unknown action '$action': use test, snapshot <folder>, run, install or swift <build|run|test>" ;;
esac
cd "$dir"

# Swift from swiftly when it is installed that way; its compat folder holds libraries some distributions name differently
if [ -f "$HOME/.local/share/swiftly/env.sh" ]; then . "$HOME/.local/share/swiftly/env.sh"; fi

. "$kit/tools/with_timeout.sh"

# The host library built, then installed - the library, its header and ooidget-app.pc - into its build folder's prefix.
# Sets host_build and libdir.
build_host() {
    local source="${host:-$kit/host}"
    host_build="$PWD/.build/ooidget-host"
    [ -z "$host" ] || host_build="$(cd "$host" && pwd)/build"
    if [ ! -f "$host_build/CMakeCache.txt" ]; then
        local configure=(-DCMAKE_BUILD_TYPE=Release "-DOOIDGET_SWIFT_DIR=$kit")
        command -v ninja >/dev/null && configure+=(-G Ninja)
        # (the built-in host's: an app's own project says where its checkouts are)
        if [ -z "$host" ]; then
            [ -z "${OOIDGET_CORE_DIR:-}" ] || configure+=("-DOOIDGET_CORE_DIR=$OOIDGET_CORE_DIR")
            [ -z "${OOIDGET_NATIVE_DIR:-}" ] || configure+=("-DOOIDGET_NATIVE_DIR=$OOIDGET_NATIVE_DIR")
        fi
        # (a failed first configuration leaves no cache behind: the next run configures again)
        with_build_timeout cmake -S "$source" -B "$host_build" "${configure[@]}" </dev/null || { rm -f "$host_build/CMakeCache.txt"; exit 1; }
    fi
    # (said at every build, not only the first: an app may start asking for the driver)
    [ -z "$driver" ] || with_build_timeout cmake -S "$source" -B "$host_build" -DOOIDGET_APP_TESTS=ON >/dev/null </dev/null
    with_build_timeout cmake --build "$host_build" --parallel </dev/null
    local prefix="$host_build/prefix"
    with_build_timeout cmake --install "$host_build/ooidget-native/app" --component ooidget_app --prefix "$prefix" >/dev/null </dev/null
    local pc
    pc="$(find "$prefix" -name ooidget-app.pc -print -quit)"
    [ -n "$pc" ] || { echo "build.sh: the host installed no ooidget-app.pc in $prefix" >&2; exit 1; }
    libdir="$(dirname "$(dirname "$pc")")"
    # (SwiftPM reads the file itself and splits its flags at spaces: a prefix with some is written out, escaped)
    if [[ "$prefix" == *" "* ]]; then
        { printf 'prefix=%s\n' "${prefix// /\\ }"; grep -v '^prefix=' "$pc"; } >"$pc.escaped"
        mv "$pc.escaped" "$pc"
    fi
    # (first: this build's library, not one installed in the system)
    export PKG_CONFIG_PATH="$(dirname "$pc")${PKG_CONFIG_PATH:+:$PKG_CONFIG_PATH}"
    if [ -x "$host_build/ooidget_app_drive" ]; then export OOIDGET_APP_DRIVE="$host_build/ooidget_app_drive"; fi
}

build_bundle() {
    if [ -d UI/src ]; then node "$kit/tools/pack.mjs" UI "$id"; fi
    local entry names
    for entry in ${types[@]+"${types[@]}"}; do
        IFS=, read -ra names <<<"${entry#*=}"
        node "$kit/tools/swift-types.mjs" UI "${entry%%=*}" "${names[@]}"
    done
}

# `swift <command> <arguments>`, its programs told where the library is (an rpath: the loader's, not a system folder).
app_swift() {
    local command="$1"
    shift
    swift "$command" -Xlinker -rpath -Xlinker "$libdir" "$@"
}

if [ "$action" = swift ]; then
    # (the build's own output on stderr: what the command prints is the caller's, such as --show-bin-path's)
    build_host >&2
    build_bundle >&2
    app_swift "$@"
    exit
fi
build_host
build_bundle
app_swift build -c release
program() { echo "$(app_swift build -c release --show-bin-path)/$id"; }

run_tests() {
    local modules=(UI/tools/*.test.mjs)
    if [ -e "${modules[0]}" ]; then with_timeout node --test "${modules[@]}" </dev/null; fi
    # (the host alone has no tests here: they are ooidget-native's)
    if [ -n "$host" ]; then (cd "$host_build" && with_timeout ctest --output-on-failure </dev/null); fi
    # (with app_swift's rpath: timeout runs a program, not a function)
    # (one test at a time: the host has one app a process, so a window's tests wait for one another, and waiting in
    #  parallel they hold the threads every other test runs on - a server's, and what is timed, starve)
    if [ -d Tests ]; then with_timeout swift test --no-parallel -Xlinker -rpath -Xlinker "$libdir" </dev/null; fi
}

# A desktop entry of the program's name gives the window (its Wayland app id) its icon and the app its launcher.
install_for_user() {
    [ "$(uname -s)" = Linux ] || { echo "install: Linux only" >&2; exit 2; }
    local data="${XDG_DATA_HOME:-$HOME/.local/share}" bin
    bin="$(program)"
    [ -x "$bin" ] || { echo "install: no program $bin (the package's executable product is named by --id)" >&2; exit 1; }
    # (the icon is the app's own to install when it has no SVG: a raster master is resized into the theme by the app's tools)
    local svg="${icon:-UI/assets/icon/$id.svg}" icon_note=""
    if [ -f "$svg" ]; then
        install -Dm644 "$svg" "$data/icons/hicolor/scalable/apps/$id.svg"
        icon_note=", $data/icons/hicolor/scalable/apps/$id.svg"
    fi
    mkdir -p "$data/applications"
    local entry=("[Desktop Entry]" "Type=Application" "Name=$name")
    [ -z "$generic_name" ] || entry+=("GenericName=$generic_name")
    [ -z "$comment" ] || entry+=("Comment=$comment")
    entry+=("Exec=\"$bin\"" "TryExec=$bin" "Icon=$id" "Terminal=false" "Categories=$categories" "StartupWMClass=$id")
    printf '%s\n' "${entry[@]}" > "$data/applications/$id.desktop"
    # (KDE's launcher keeps a cache of entries: refreshed, or it may start a moved build's old path)
    if command -v kbuildsycoca6 >/dev/null; then kbuildsycoca6 >/dev/null 2>&1; fi
    echo "installed: $data/applications/$id.desktop$icon_note"
}

case "$action" in
    test) run_tests ;;
    snapshot) "$(program)" --snapshot "$1" ;;
    run) "$(program)" ;;
    install) install_for_user ;;
esac
