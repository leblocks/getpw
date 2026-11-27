set shell := ["pwsh", "-NoLogo", "-NoProfile", "-Command"]

alpine_image := "alpine:3.23"
debian_image := "debian:bookworm-slim"
ubuntu_image := "ubuntu:24.04"
shellcheck_image := "koalaman/shellcheck-alpine:stable"

default:
    just --list

_check-docker:
    @pwsh -NoLogo -NoProfile -Command 'if (-not (Get-Command docker -ErrorAction SilentlyContinue)) { throw "docker executable not found in PATH" }; docker info >$null 2>&1; if ($LASTEXITCODE -ne 0) { throw "Docker daemon is not running or unreachable" }'

lint:
    @pwsh -NoLogo -NoProfile -Command 'Write-Host "Running shellcheck..."; if (Get-Command shellcheck -ErrorAction SilentlyContinue) { shellcheck -s sh docs/sh tests/run_unit.sh tests/run_integration.sh } else { just _check-docker; docker run --rm -v "${PWD}:/mnt:ro" -w /mnt {{shellcheck_image}} -s sh docs/sh tests/run_unit.sh tests/run_integration.sh }'

test-unit: _check-docker
    Write-Host "=== Running unit tests on Alpine (ash) ==="
    docker run --rm -v "${PWD}:/app:ro" -w /app {{alpine_image}} sh -c "apk add --no-cache curl tar gzip >/dev/null 2>&1 && sh tests/run_unit.sh"
    Write-Host "=== Running unit tests on Debian Slim (dash) ==="
    docker run --rm -v "${PWD}:/app:ro" -w /app {{debian_image}} sh -c "apt-get update -qq >/dev/null 2>&1 && apt-get install -y -qq curl tar gzip >/dev/null 2>&1 && dash tests/run_unit.sh"
    Write-Host "=== Running unit tests on Ubuntu (bash) ==="
    docker run --rm -v "${PWD}:/app:ro" -w /app {{ubuntu_image}} sh -c "apt-get update -qq >/dev/null 2>&1 && apt-get install -y -qq curl tar gzip >/dev/null 2>&1 && bash tests/run_unit.sh"

test-integration: _check-docker
    Write-Host "=== Running integration tests on Alpine (ash) ==="
    docker run --rm -v "${PWD}:/app:ro" -w /app {{alpine_image}} sh -c "apk add --no-cache curl tar gzip python3 >/dev/null 2>&1 && sh tests/run_integration.sh"
    Write-Host "=== Running integration tests on Debian Slim (dash) ==="
    docker run --rm -v "${PWD}:/app:ro" -w /app {{debian_image}} sh -c "apt-get update -qq >/dev/null 2>&1 && apt-get install -y -qq curl tar gzip python3 >/dev/null 2>&1 && dash tests/run_integration.sh"
    Write-Host "=== Running integration tests on Ubuntu (bash) ==="
    docker run --rm -v "${PWD}:/app:ro" -w /app {{ubuntu_image}} sh -c "apt-get update -qq >/dev/null 2>&1 && apt-get install -y -qq curl tar gzip python3 >/dev/null 2>&1 && bash tests/run_integration.sh"

test: test-unit test-integration

check: lint test

ci-watch:
    gh run watch

release version:
    gh release create "v{{version}}" --generate-notes
