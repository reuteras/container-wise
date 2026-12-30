#!/bin/bash
# Smoke test the image: WISE starts with the included configuration, and
# answers lookups with a configuration mounted as described in README.md.
#
#   tests/run.sh <image>
set -euo pipefail

image=${1:?usage: tests/run.sh <image>}
container=
tmp=$(mktemp -d)

cleanup() {
    [ -z "$container" ] || docker rm -f "$container" >/dev/null
    rm -rf "${tmp:?}"
}
trap cleanup EXIT

fail() {
    echo "FAIL: $*" >&2
    [ -z "$container" ] || docker logs "$container" >&2
    exit 1
}

# Start WISE and wait until it answers. Fails if it stops or never answers.
# Sets $container and $url.
start() {
    [ -z "$container" ] || docker rm -f "$container" >/dev/null
    container=$(docker run -d -p 127.0.0.1::8081 "$@" "$image")
    for _ in $(seq 60); do
        # No port: the container has stopped.
        url="http://$(docker port "$container" 8081/tcp 2>/dev/null)" || return 1
        if curl -fsS -o /dev/null "$url/fields" 2>/dev/null; then
            return
        fi
        sleep 1
    done
    return 1
}

start || fail "WISE does not start with the included configuration"
echo "wise: starts with the included configuration"

chmod 755 "$tmp"
echo "192.0.2.1" >"$tmp/test.ips"
cat >"$tmp/wiseService.ini" <<'EOF'
[wiseService]
port=8081

[file:test]
file=/tmp/test.ips
type=ip
tags=smoketest
EOF
chmod 644 "$tmp"/*
start -v "$tmp/wiseService.ini:/opt/arkime/wiseService/wiseService.ini:ro" \
    -v "$tmp/test.ips:/tmp/test.ips:ro" || fail "WISE does not answer"
listed=$(curl -fsS "$url/ip/192.0.2.1")
[[ $listed == *smoketest* ]] || fail "192.0.2.1 did not get its tag: $listed"
other=$(curl -fsS "$url/ip/192.0.2.2")
[[ $other != *smoketest* ]] || fail "192.0.2.2 got a tag: $other"
echo "wise: looked up an address in a mounted list"
