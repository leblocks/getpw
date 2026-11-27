#!/bin/sh
set -eu

# Unit test suite for getpw (sh)
# Offline, fast POSIX sh tests

TESTS_RUN=0
TESTS_PASSED=0
TESTS_FAILED=0

pass() {
  TESTS_RUN=$((TESTS_RUN + 1))
  TESTS_PASSED=$((TESTS_PASSED + 1))
  printf '  PASS: %s\n' "$1"
}

fail() {
  TESTS_RUN=$((TESTS_RUN + 1))
  TESTS_FAILED=$((TESTS_FAILED + 1))
  printf '  FAIL: %s - %s\n' "$1" "$2"
}

# Resolve directory of this script and source sh in test mode
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

# Source the installer in library mode
export GETPW_SOURCE_ONLY=1
# shellcheck source=/dev/null
. "$REPO_ROOT/docs/sh"

printf 'Running getpw unit tests...\n'

# 1. Test build_asset_name
test_build_asset_name() {
  name_glibc_x64="$(build_asset_name "7.4.6" "glibc" "x64")"
  if [ "$name_glibc_x64" = "powershell-7.4.6-linux-x64.tar.gz" ]; then
    pass "build_asset_name glibc x64"
  else
    fail "build_asset_name glibc x64" "got '$name_glibc_x64'"
  fi

  name_glibc_arm64="$(build_asset_name "7.4.6" "glibc" "arm64")"
  if [ "$name_glibc_arm64" = "powershell-7.4.6-linux-arm64.tar.gz" ]; then
    pass "build_asset_name glibc arm64"
  else
    fail "build_asset_name glibc arm64" "got '$name_glibc_arm64'"
  fi

  name_musl_x64="$(build_asset_name "7.4.6" "musl" "x64")"
  if [ "$name_musl_x64" = "powershell-7.4.6-linux-musl-x64.tar.gz" ]; then
    pass "build_asset_name musl x64"
  else
    fail "build_asset_name musl x64" "got '$name_musl_x64'"
  fi

  name_musl_arm64="$(build_asset_name "7.4.6" "musl" "arm64")"
  if [ "$name_musl_arm64" = "powershell-7.4.6-linux-musl-arm64.tar.gz" ]; then
    pass "build_asset_name musl arm64"
  else
    fail "build_asset_name musl arm64" "got '$name_musl_arm64'"
  fi
}

# 2. Test parse_arguments
test_parse_arguments() {
  QUIET=0
  SHOW_HELP=0
  VERSION=""
  parse_arguments -q 7.4.5
  if [ "$QUIET" -eq 1 ] && [ "$VERSION" = "7.4.5" ]; then
    pass "parse_arguments flag and positional"
  else
    fail "parse_arguments flag and positional" "QUIET=$QUIET, VERSION=$VERSION"
  fi

  QUIET=0
  SHOW_HELP=0
  VERSION=""
  parse_arguments --help
  if [ "$SHOW_HELP" -eq 1 ]; then
    pass "parse_arguments --help"
  else
    fail "parse_arguments --help" "SHOW_HELP=$SHOW_HELP"
  fi

  QUIET=0
  SHOW_HELP=0
  VERSION=""
  parse_arguments -- v7.4.6
  if [ "$VERSION" = "v7.4.6" ]; then
    pass "parse_arguments with -- separator"
  else
    fail "parse_arguments with -- separator" "VERSION=$VERSION"
  fi
}

# 3. Test resolve_latest_version mock override
test_resolve_latest_version_mock() {
  export GETPW_TEST_RESOLVED_VERSION="7.4.6"
  resolved="$(resolve_latest_version)"
  if [ "$resolved" = "7.4.6" ]; then
    pass "resolve_latest_version with mock env var"
  else
    fail "resolve_latest_version with mock env var" "got '$resolved'"
  fi
  unset GETPW_TEST_RESOLVED_VERSION
}

# 4. Test platform and libc detection on running system
test_detection() {
  detect_platform
  if [ "$OS" = "Linux" ] && [ -n "$ARCH_TARGET" ] && [ -n "$LIBC" ]; then
    pass "detect_platform on Linux (arch: $ARCH_TARGET, libc: $LIBC)"
  else
    fail "detect_platform" "OS=$OS, ARCH_TARGET=$ARCH_TARGET, LIBC=$LIBC"
  fi
}

# 5. Test preflight tool checks
test_preflight_tools() {
  check_preflight_tools
  if [ -n "$DOWNLOADER" ]; then
    pass "check_preflight_tools found downloader: $DOWNLOADER"
  else
    fail "check_preflight_tools" "DOWNLOADER is empty"
  fi
}

test_build_asset_name
test_parse_arguments
test_resolve_latest_version_mock
test_detection
test_preflight_tools

printf '\nUnit test summary: %d run, %d passed, %d failed\n' "$TESTS_RUN" "$TESTS_PASSED" "$TESTS_FAILED"
if [ "$TESTS_FAILED" -ne 0 ]; then
  exit 1
fi
