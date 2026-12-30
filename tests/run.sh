#!/bin/bash
# Smoke test an image: start it and check that the tool in it does its job.
#
#   tests/run.sh fq|hfinger|marimo|ndpi|nginx|snort2suricata|zeek <image>
#
# tests/pcap/wikipedia.pcap is Zeek's test trace
# testing/btest/Traces/wikipedia.pcap from https://github.com/zeek/zeek at
# commit 50c424a68330fd4c81f20ab57b2bb97bddcb3f96 (BSD license, see COPYING
# there). It holds DNS lookups and HTTP requests to www.wikipedia.org.
set -euo pipefail

PCAP_SHA256=11d2ce14fcb893f3ca6d77a02344fdb1d087b1546b53fffb64b836943a1113b6

tool=${1:?usage: tests/run.sh <tool> <image>}
image=${2:?usage: tests/run.sh <tool> <image>}
here=$(cd "$(dirname "$0")" && pwd)
pcap="$here/pcap/wikipedia.pcap"

echo "$PCAP_SHA256  $pcap" | sha256sum -c --quiet -

fail() {
    echo "FAIL: $*" >&2
    exit 1
}

# Start the image in the background and wait until its HEALTHCHECK passes.
# Sets $container.
start_healthy() {
    local status
    container=$(docker run -d "$@" "$image")
    trap 'docker rm -f "$container" >/dev/null' EXIT
    for _ in $(seq 120); do
        status=$(docker inspect -f '{{.State.Status}} {{.State.Health.Status}}' "$container")
        case "$status" in
        "running healthy") return ;;
        "running starting") sleep 1 ;;
        *) break ;;
        esac
    done
    docker logs "$container" >&2
    fail "the container is not healthy: $status"
}

case "$tool" in
fq)
    fq() {
        docker run --rm -v "$pcap:/pcap/test.pcap:ro" "$image" "$1" /pcap/test.pcap
    }
    packets=$(fq '.packets | length')
    [ "$packets" = 136 ] || fail "fq found $packets packets, not 136"
    dns=$(fq '[grep_by(format == "dns")] | length')
    [ "$dns" -gt 0 ] || fail "fq decoded no DNS"
    echo "fq: $packets packets, $dns DNS messages"
    ;;
hfinger)
    out=$(docker run --rm -v "$pcap:/pcap/test.pcap:ro" "$image" \
        hfinger -f /pcap/test.pcap) || fail "hfinger exited non-zero"
    [[ $out == *'"fingerprint": "'[!\"]* ]] || fail "no fingerprints: $out"
    echo "hfinger: fingerprinted HTTP requests"
    ;;
marimo)
    # The default command, as in docker-compose.yml. --sandbox makes uv
    # download packages, so this needs network access.
    start_healthy -p 127.0.0.1::2718
    page=$(curl -fsS "http://$(docker port "$container" 2718/tcp)/")
    grep -qi '<title>.*app' <<<"$page" ||
        fail "marimo does not serve the notebook"
    echo "marimo: healthy and serving the notebook"
    ;;
nginx)
    start_healthy -p 127.0.0.1::80
    # The server only answers to the name localhost (server_name).
    port=$(docker port "$container" 80/tcp)
    url="http://localhost:${port##*:}"
    curl -fsS -T "$pcap" "$url/upload/test.pcap" || fail "upload failed"
    curl -fsS "$url/upload/test.pcap" | cmp - "$pcap" || fail "the uploaded file differs"
    outside=$(curl -sS -o /dev/null -w '%{http_code}' -T "$pcap" "$url/test.pcap")
    [[ $outside == 4* ]] || fail "upload outside /upload/ gave $outside"
    head -c 20000000 /dev/zero | curl -fsS -T - "$url/upload/big" ||
        fail "a 20 MB upload failed"
    echo "nginx: uploaded and fetched a file"
    ;;
snort2suricata)
    tmp=$(mktemp -d)
    trap 'rm -rf "${tmp:?}"' EXIT
    chmod 755 "$tmp"
    # Convert the rules in $1. The time limit is there because the parser
    # never returns for some comments; --init lets the signal through.
    convert() {
        printf '%s\n' "$1" >"$tmp/rule.txt"
        timeout 20 docker run --rm --init --network none \
            -v "$tmp/rule.txt:/go/src/app/rule.txt:ro" "$image"
    }
    # shellcheck disable=SC2016 # $HOME_NET is a Snort variable
    http='alert tcp $HOME_NET any -> $EXTERNAL_NET $HTTP_PORTS (msg:"Test GET"; flow:to_server,established; content:"evil"; http_uri; nocase; sid:1000001; rev:1;)'
    long="# $(printf '%070000d' 0)"

    # Comments, blank lines, disabled rules and long lines are kept.
    rules="# a comment"$'\n'"$http"$'\n\n'"$long"$'\n'"#$http"$'\n'"$http"
    out=$(convert "$rules") || fail "valid rules gave an error"
    [ "$out" = "$rules" ] || fail "the rules were not converted"

    # A broken rule is reported, and the others are still converted.
    bad='alert tcp any any -> any any (msg:"broken"; sid:x;)'
    if out=$(convert "$http"$'\n'"$bad"$'\n'"$http" 2>"$tmp/stderr"); then
        fail "a broken rule gave exit status 0"
    fi
    [ "$out" = "$http"$'\n'"$http" ] || fail "the rules around a broken one were not converted"
    grep -q '^rule.txt:2: not converted' "$tmp/stderr" || fail "a broken rule was not reported"

    if docker run --rm --network none "$image" 2>/dev/null; then
        fail "a missing rule.txt gave exit status 0"
    fi
    echo "snort2suricata: converted rules"
    ;;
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
        grep -qE "^\s+$proto\s+packets:" <<<"$detected" ||
            { printf '%s\n' "$report" >&2; fail "nDPI did not detect $proto"; }
    done
    echo "ndpi: detected DNS, HTTP and Wikipedia"
    ;;
*)
    fail "unknown tool: $tool"
    ;;
esac
