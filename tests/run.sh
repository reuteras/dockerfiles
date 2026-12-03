#!/bin/bash
# Smoke test an image against a known pcap.
#
#   tests/run.sh zeek <image>
#   tests/run.sh ndpi <image>
#
# tests/pcap/wikipedia.pcap is Zeek's test trace
# testing/btest/Traces/wikipedia.pcap from https://github.com/zeek/zeek at
# commit 50c424a68330fd4c81f20ab57b2bb97bddcb3f96 (BSD license, see COPYING
# there). It holds DNS lookups and HTTP requests to www.wikipedia.org.
set -euo pipefail

PCAP_SHA256=11d2ce14fcb893f3ca6d77a02344fdb1d087b1546b53fffb64b836943a1113b6

tool=${1:?usage: tests/run.sh zeek|ndpi <image>}
image=${2:?usage: tests/run.sh zeek|ndpi <image>}
here=$(cd "$(dirname "$0")" && pwd)
pcap="$here/pcap/wikipedia.pcap"

echo "$PCAP_SHA256  $pcap" | sha256sum -c --quiet -

fail() {
    echo "FAIL: $*" >&2
    exit 1
}

case "$tool" in
zeek)
    out=$(mktemp -d)
    trap 'rm -rf "$out"' EXIT
    chmod 777 "$out"
    # Load the zkg packages ("packages") as well: a package that does not
    # load makes zeek exit non-zero before it reads the trace.
    docker run --rm \
        -v "$pcap:/pcap/test.pcap:ro" -v "$out:/output" -w /output \
        "$image" zeek -C -r /pcap/test.pcap packages 2>"$out/stderr" ||
        { cat "$out/stderr" >&2; fail "zeek exited non-zero"; }
    if grep -E '^(error|fatal)' "$out/stderr" >&2; then
        fail "zeek reported errors"
    fi
    for log in conn dns http; do
        [ -s "$out/$log.log" ] || fail "no $log.log"
    done
    grep -q 'www\.wikipedia\.org' "$out/http.log" || fail "http.log has no www.wikipedia.org"
    echo "zeek: $(grep -vc '^#' "$out/dns.log") dns, $(grep -vc '^#' "$out/http.log") http log lines"
    ;;
ndpi)
    report=$(docker run --rm -v "$pcap:/pcap/test.pcap:ro" "$image" \
        ndpiReader -i /pcap/test.pcap)
    detected=$(printf '%s\n' "$report" | sed -n '/^Detected protocols:/,/^$/p')
    for proto in DNS HTTP Wikipedia; do
        printf '%s\n' "$detected" | grep -qE "^\s+$proto\s+packets:" ||
            { printf '%s\n' "$report" >&2; fail "nDPI did not detect $proto"; }
    done
    echo "ndpi: detected DNS, HTTP and Wikipedia"
    ;;
*)
    fail "unknown tool: $tool"
    ;;
esac
