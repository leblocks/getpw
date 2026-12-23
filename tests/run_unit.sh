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
  VERIFY_CHECKSUM=0
  parse_arguments -q 7.4.5
  if [ "$QUIET" -eq 1 ] && [ "$VERSION" = "7.4.5" ]; then
    pass "parse_arguments flag and positional"
  else
    fail "parse_arguments flag and positional" "QUIET=$QUIET, VERSION=$VERSION"
  fi

  QUIET=0
  SHOW_HELP=0
  VERSION=""
  VERIFY_CHECKSUM=0
  parse_arguments --help
  if [ "$SHOW_HELP" -eq 1 ]; then
    pass "parse_arguments --help"
  else
    fail "parse_arguments --help" "SHOW_HELP=$SHOW_HELP"
  fi

  QUIET=0
  SHOW_HELP=0
  VERSION=""
  VERIFY_CHECKSUM=0
  parse_arguments -- v7.4.6
  if [ "$VERSION" = "v7.4.6" ]; then
    pass "parse_arguments with -- separator"
  else
    fail "parse_arguments with -- separator" "VERSION=$VERSION"
  fi

  QUIET=0
  SHOW_HELP=0
  VERSION=""
  VERIFY_CHECKSUM=0
  parse_arguments --verify-checksum -q 7.4.6
  if [ "$VERIFY_CHECKSUM" -eq 1 ] && [ "$QUIET" -eq 1 ] && [ "$VERSION" = "7.4.6" ]; then
    pass "parse_arguments --verify-checksum"
  else
    fail "parse_arguments --verify-checksum" "VERIFY_CHECKSUM=$VERIFY_CHECKSUM, QUIET=$QUIET, VERSION=$VERSION"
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

# 6. Test normalize_bool and is_valid_sha256
test_checksum_helpers() {
  if [ "$(normalize_bool "1")" = "1" ] &&
     [ "$(normalize_bool "true")" = "1" ] &&
     [ "$(normalize_bool "YES")" = "1" ] &&
     [ "$(normalize_bool "0")" = "0" ] &&
     [ "$(normalize_bool "false")" = "0" ] &&
     [ "$(normalize_bool "")" = "0" ]; then
    pass "normalize_bool valid values"
  else
    fail "normalize_bool valid values" "unexpected normalized output"
  fi

  if normalize_bool "invalid" >/dev/null 2>&1; then
    fail "normalize_bool invalid value" "expected non-zero exit"
  else
    pass "normalize_bool rejects invalid value"
  fi

  valid_digest="6f6015203c47806c5cc444c19d8ed019695e610fbd948154264bf9ca8e157561"
  if is_valid_sha256 "$valid_digest" &&
     ! is_valid_sha256 "abcd" &&
     ! is_valid_sha256 "zzzz15203c47806c5cc444c19d8ed019695e610fbd948154264bf9ca8e157561"; then
    pass "is_valid_sha256 validates length and hex characters"
  else
    fail "is_valid_sha256" "validation returned unexpected result"
  fi
}

# 7. Test checksum parsing and verification with local fixture files
test_checksum_verification() {
  fixture_dir="$(mktemp -d /tmp/getpw_unit_checksum.XXXXXX)"
  trap 'rm -rf "$fixture_dir"' EXIT INT TERM

  sample_file="$fixture_dir/powershell-7.4.6-linux-x64.tar.gz"
  printf 'mock powershell archive content\n' > "$sample_file"

  if ! active_tool="$(detect_sha256_tool)"; then
    fail "detect_sha256_tool" "no SHA-256 tool available on system"
    return
  fi

  sample_hash="$(compute_sha256 "$sample_file" "$active_tool")"
  upper_hash="$(printf '%s' "$sample_hash" | tr 'a-f' 'A-F')"
  wrong_hash="0000000000000000000000000000000000000000000000000000000000000000"

  # Test hashes.sha256 parser across formats (two spaces, *, ./, uppercase, CRLF, prefix collision)
  hashes_fixture="$fixture_dir/hashes.sha256"
  {
    printf '%s  powershell-7.4.6-linux-x64-fxdependent.tar.gz\r\n' "$wrong_hash"
    printf '%s *powershell-7.4.6-linux-x64.tar.gz\r\n' "$upper_hash"
    printf '%s  ./powershell-7.4.6-linux-musl-x64.tar.gz\r\n' "$sample_hash"
    printf '%s  powershell-7.4.6-linux-arm64.tar.gz\r\n' "$sample_hash"
  } > "$hashes_fixture"

  parsed_star="$(extract_expected_checksum "$hashes_fixture" "powershell-7.4.6-linux-x64.tar.gz")"
  parsed_dot="$(extract_expected_checksum "$hashes_fixture" "powershell-7.4.6-linux-musl-x64.tar.gz")"
  parsed_plain="$(extract_expected_checksum "$hashes_fixture" "powershell-7.4.6-linux-arm64.tar.gz")"

  if [ "$parsed_star" = "$sample_hash" ] &&
     [ "$parsed_dot" = "$sample_hash" ] &&
     [ "$parsed_plain" = "$sample_hash" ]; then
    pass "extract_expected_checksum handles *, ./, uppercase, CRLF, and exact match"
  else
    fail "extract_expected_checksum formats" "star=$parsed_star dot=$parsed_dot plain=$parsed_plain expected=$sample_hash"
  fi

  if extract_expected_checksum "$hashes_fixture" "powershell-9.9.9-linux-x64.tar.gz" >/dev/null 2>&1; then
    fail "extract_expected_checksum missing asset" "expected non-zero exit"
  else
    pass "extract_expected_checksum fails on missing asset"
  fi

  # Verify matching checksum succeeds
  if verify_archive_checksum "$sample_file" "$hashes_fixture" "powershell-7.4.6-linux-x64.tar.gz" >/dev/null 2>&1; then
    pass "verify_archive_checksum succeeds on valid checksum ($active_tool)"
  else
    fail "verify_archive_checksum valid" "expected zero exit"
  fi

  # Verify openssl fallback matches active_tool when both exist
  if command -v openssl >/dev/null 2>&1; then
    openssl_hash="$(compute_sha256 "$sample_file" "openssl")"
    if [ "$openssl_hash" = "$sample_hash" ]; then
      pass "compute_sha256 openssl matches $active_tool"
    else
      fail "compute_sha256 openssl" "got '$openssl_hash', expected '$sample_hash'"
    fi
  fi

  # Verify mismatched checksum fails
  mismatch_fixture="$fixture_dir/mismatch.sha256"
  printf '%s *powershell-7.4.6-linux-x64.tar.gz\n' "$wrong_hash" > "$mismatch_fixture"
  if verify_archive_checksum "$sample_file" "$mismatch_fixture" "powershell-7.4.6-linux-x64.tar.gz" >/dev/null 2>&1; then
    fail "verify_archive_checksum mismatch" "expected non-zero exit"
  else
    pass "verify_archive_checksum fails on checksum mismatch"
  fi

  # Verify invalid digest format fails
  bad_digest_fixture="$fixture_dir/bad_digest.sha256"
  printf 'not-a-valid-sha256  powershell-7.4.6-linux-x64.tar.gz\n' > "$bad_digest_fixture"
  if verify_archive_checksum "$sample_file" "$bad_digest_fixture" "powershell-7.4.6-linux-x64.tar.gz" >/dev/null 2>&1; then
    fail "verify_archive_checksum invalid digest" "expected non-zero exit"
  else
    pass "verify_archive_checksum fails on invalid digest"
  fi

  # Verify missing hashes file fails
  if verify_archive_checksum "$sample_file" "$fixture_dir/nonexistent.sha256" "powershell-7.4.6-linux-x64.tar.gz" >/dev/null 2>&1; then
    fail "verify_archive_checksum missing hashes file" "expected non-zero exit"
  else
    pass "verify_archive_checksum fails on missing hashes file"
  fi

  # Verify missing SHA-256 tool fails
  empty_bin="$fixture_dir/empty_bin"
  mkdir -p "$empty_bin"
  if (PATH="$empty_bin"; verify_archive_checksum "$sample_file" "$hashes_fixture" "powershell-7.4.6-linux-x64.tar.gz") >/dev/null 2>&1; then
    fail "verify_archive_checksum missing verifier" "expected non-zero exit when no sha256 tool exists"
  else
    pass "verify_archive_checksum fails when no sha256 tool is available"
  fi

  rm -rf "$fixture_dir"
  trap - EXIT INT TERM
}

test_build_asset_name
test_parse_arguments
test_resolve_latest_version_mock
test_detection
test_preflight_tools
test_checksum_helpers
test_checksum_verification

printf '\nUnit test summary: %d run, %d passed, %d failed\n' "$TESTS_RUN" "$TESTS_PASSED" "$TESTS_FAILED"
if [ "$TESTS_FAILED" -ne 0 ]; then
  exit 1
fi
