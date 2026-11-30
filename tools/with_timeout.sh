# Sourced by build.sh and test.sh. A test that hangs must fail the run, not stall it: every test step has this long.
# GNU `timeout` (Linux, or `gtimeout` from Homebrew's coreutils on macOS); else perl, which macOS ships: alarm survives
# the exec and kills the command.
TEST_TIMEOUT_SECONDS=900
with_timeout() {
    if command -v timeout >/dev/null; then timeout "$TEST_TIMEOUT_SECONDS" "$@"
    elif command -v gtimeout >/dev/null; then gtimeout "$TEST_TIMEOUT_SECONDS" "$@"
    else perl -e 'alarm shift; exec @ARGV or die "exec: $!"' "$TEST_TIMEOUT_SECONDS" "$@"
    fi
}
