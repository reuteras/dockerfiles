#!/usr/bin/env bats
# Tests elastic-linux-lpe-lab/generate-env.sh.

setup() {
    LAB="$BATS_TEST_DIRNAME/../elastic-linux-lpe-lab"
    cd "$BATS_TEST_TMPDIR" || return 1
    cp "$LAB/.env.example" .
}

value() {
    sed -n "s/^$1=//p" .env
}

@test "fills in the secrets and keeps everything else" {
    run "$LAB/generate-env.sh"
    [ "$status" -eq 0 ]
    [[ "$(value ELASTIC_PASSWORD)" =~ ^[0-9a-f]{48}$ ]]
    [[ "$(value KIBANA_PASSWORD)" =~ ^[0-9a-f]{48}$ ]]
    [[ "$(value KIBANA_ENCRYPTION_KEY)" =~ ^[0-9a-f]{64}$ ]]
    [ "$(value ELASTIC_PASSWORD)" != "$(value KIBANA_PASSWORD)" ]
    secrets='^(ELASTIC_PASSWORD|KIBANA_PASSWORD|KIBANA_ENCRYPTION_KEY)='
    diff <(grep -vE "$secrets" .env.example) <(grep -vE "$secrets" .env)
}

@test "does not print the secrets" {
    run "$LAB/generate-env.sh"
    [ "$status" -eq 0 ]
    [[ "$output" != *"$(value ELASTIC_PASSWORD)"* ]]
    [[ "$output" != *"$(value KIBANA_PASSWORD)"* ]]
    [[ "$output" != *"$(value KIBANA_ENCRYPTION_KEY)"* ]]
}

@test "only the owner can read the file, and no temporary file is left" {
    umask 022
    "$LAB/generate-env.sh"
    [ "$(stat -c %a .env)" = 600 ]
    [ "$(find . -type f | sort | tr '\n' ' ')" = "./.env ./.env.example " ]
}

@test "new secrets each time" {
    "$LAB/generate-env.sh" .env.example first
    "$LAB/generate-env.sh" .env.example second
    [ "$(grep ELASTIC_PASSWORD first)" != "$(grep ELASTIC_PASSWORD second)" ]
}

@test "never overwrites an existing file" {
    echo "KEEP=me" >.env
    run "$LAB/generate-env.sh"
    [ "$status" -eq 1 ]
    [[ "$output" == *"Refusing to overwrite"* ]]
    [ "$(cat .env)" = "KEEP=me" ]
}

@test "a missing template is an error" {
    run "$LAB/generate-env.sh" missing out
    [ "$status" -eq 1 ]
    [[ "$output" == *"Template not found: missing"* ]]
    [ ! -e out ]
}

@test "leaves nothing behind when openssl fails or is missing" {
    mkdir bin
    printf '#!/bin/sh\nexit 1\n' >bin/openssl
    chmod +x bin/openssl
    PATH="$PWD/bin:$PATH" run "$LAB/generate-env.sh"
    [ "$status" -ne 0 ]
    [ ! -e .env ]

    # Only bash is left in PATH.
    mkdir only
    ln -s "$(command -v bash)" only/bash
    PATH="$PWD/only" run "$BASH" "$LAB/generate-env.sh"
    [ "$status" -eq 1 ]
    [[ "$output" == *"openssl is required"* ]]
    [ ! -e .env ]
}
