# Sourced by build.sh and test.sh. A step that hangs must fail the run, not stall it: every test step has
# TEST_TIMEOUT_SECONDS, every build step BUILD_TIMEOUT_SECONDS (a first build of the host is long).
# GNU `timeout` (Linux, or `gtimeout` from Homebrew's coreutils on macOS), which kills what ignores its first signal ten
# seconds later; else perl, which macOS ships: alarm survives the exec and kills the command.
TEST_TIMEOUT_SECONDS=900
BUILD_TIMEOUT_SECONDS=3600
run_within() {
    local seconds="$1"
    shift
    if command -v timeout >/dev/null; then timeout -k 10 "$seconds" "$@"
    elif command -v gtimeout >/dev/null; then gtimeout -k 10 "$seconds" "$@"
    else perl -e 'alarm shift; exec @ARGV or die "exec: $!"' "$seconds" "$@"
    fi
}
with_timeout() { run_within "$TEST_TIMEOUT_SECONDS" "$@"; }
with_build_timeout() { run_within "$BUILD_TIMEOUT_SECONDS" "$@"; }
