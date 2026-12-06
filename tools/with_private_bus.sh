#!/usr/bin/env bash
# A command run on a message bus of its own, with no services to be started on it: what it asks the desktop for is not
# there unless the command puts it there, and the person's session is out of reach. For the tests of what talks D-Bus.
#   tools/with_private_bus.sh <command> [argument...]
set -euo pipefail
kit="$(cd "$(dirname "$0")" && pwd)"
[ $# -gt 0 ] || { echo "usage: with_private_bus.sh <command> [argument...]" >&2; exit 2; }
exec env -u DBUS_SESSION_BUS_ADDRESS dbus-run-session --config-file="$kit/secret-test/bus.conf" -- \
    env OOIDGET_PRIVATE_BUS=1 "$@"
