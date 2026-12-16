#!/usr/bin/env bash
# Starts the homeserver with the configuration deploy/install.sh writes. The other tests use dev/tuwunel.toml,
# so they do not notice when a new Tuwunel refuses a setting of the installer.
#
#   dev/check-install-config.sh [TUWUNEL_BINARY]
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BIN="$(realpath "${1:-$ROOT/forks/tuwunel/target/debug/tuwunel}")"
PORT="${PORT:-18008}"
TMP="$(mktemp -d)"
server=""
trap '[[ -z "$server" ]] || kill "$server" 2>/dev/null || true; rm -rf "$TMP"' EXIT

# The installer's own write_configs, without running the installer.
[[ "$(tail -n 1 "$ROOT/deploy/install.sh")" == 'main "$@"' ]] || { echo "install.sh no longer ends in main" >&2; exit 1; }
sed '$d' "$ROOT/deploy/install.sh" > "$TMP/install-functions.sh"
(
	# shellcheck disable=SC1091
	. "$TMP/install-functions.sh"
	chown() { :; }
	DIR="$TMP" DOMAIN=chat.example.org EMAIL="" PUBLIC_IP=192.0.2.1 LOW_MEMORY=1
	TUWUNEL_DATA=./data/tuwunel REGISTRATION_TOKEN=test LIVEKIT_KEY=key LIVEKIT_SECRET=secret
	mkdir -p "$DIR/config" "$DIR/data/tuwunel"
	write_configs
)
# Only the paths and the port change: the container provides the originals.
sed -i -e "s|^database_path = .*|database_path = \"$TMP/data/tuwunel\"|" \
	-e 's|^address = .*|address = ["127.0.0.1"]|' -e "s|^port = .*|port = $PORT|" "$TMP/config/tuwunel.toml"

TUWUNEL_CONFIG="$TMP/config/tuwunel.toml" "$BIN" > "$TMP/server.log" 2>&1 &
server=$!
for _ in $(seq 1 60); do
	if curl -sf "http://127.0.0.1:$PORT/_matrix/client/versions" > /dev/null; then
		echo "the homeserver starts with the installer's configuration"
		exit 0
	fi
	kill -0 "$server" 2>/dev/null || break
	sleep 1
done
echo "the homeserver does not start with the configuration deploy/install.sh writes:" >&2
cat "$TMP/server.log" >&2
exit 1
