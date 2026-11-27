#!/bin/sh
set -eu

# Integration test suite for getpw
# Tests end-to-end installation, symlinks, Case A & B idempotency, and error handling.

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

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

# Set up an isolated test home directory
TEST_HOME="$(mktemp -d /tmp/getpw_test_home.XXXXXX)"
export HOME="$TEST_HOME"

# Set up local mock HTTP server or mock file server
MOCK_SERVER_DIR="$(mktemp -d /tmp/getpw_mock_srv.XXXXXX)"

cleanup() {
  if [ -n "${SERVER_PID:-}" ]; then
    kill "$SERVER_PID" 2>/dev/null || true
  fi
  rm -rf "$TEST_HOME" "$MOCK_SERVER_DIR"
}
trap cleanup EXIT INT TERM

# Detect current arch and libc to prepare mock tarball
ARCH_RAW="$(uname -m)"
case "$ARCH_RAW" in
  x86_64|amd64) ARCH="x64" ;;
  aarch64|arm64) ARCH="arm64" ;;
  *) ARCH="x64" ;;
esac

LIBC="glibc"
if ldd --version 2>&1 | grep -iq "musl"; then
  LIBC="musl"
elif ls /lib/ld-musl-*.so* /lib64/ld-musl-*.so* >/dev/null 2>&1; then
  LIBC="musl"
fi

create_mock_tarball() {
  ver="$1"
  stage_dir="$MOCK_SERVER_DIR/stage_$ver"
  mkdir -p "$stage_dir"
  cat <<'EOF' > "$stage_dir/pwsh"
#!/bin/sh
echo "PowerShell (mock) version $0"
EOF
  chmod +x "$stage_dir/pwsh"

  if [ "$LIBC" = "musl" ]; then
    asset="powershell-${ver}-linux-musl-${ARCH}.tar.gz"
  else
    asset="powershell-${ver}-linux-${ARCH}.tar.gz"
  fi

  tar -czf "$MOCK_SERVER_DIR/$asset" -C "$stage_dir" pwsh
  rm -rf "$stage_dir"
}

create_mock_tarball "7.4.5"
create_mock_tarball "7.4.6"

# Start simple HTTP server for mock assets using python3 or busybox nc or test fallback
PORT=8899
SERVER_PID=""
if command -v python3 >/dev/null 2>&1; then
  (cd "$MOCK_SERVER_DIR" && python3 -m http.server "$PORT" >/dev/null 2>&1) &
  SERVER_PID=$!
  sleep 1
  export GETPW_BASE_URL="http://127.0.0.1:${PORT}"
elif command -v busybox >/dev/null 2>&1 && busybox httpd -h "$MOCK_SERVER_DIR" -p "$PORT" 2>/dev/null; then
  sleep 1
  export GETPW_BASE_URL="http://127.0.0.1:${PORT}"
else
  # If no python3 or busybox, we can test file:// URLs if curl/wget supports file://
  export GETPW_BASE_URL="file://${MOCK_SERVER_DIR}"
fi

INSTALLER="$REPO_ROOT/docs/sh"

printf 'Running getpw integration tests (HOME=%s, LIBC=%s, ARCH=%s)...\n' "$HOME" "$LIBC" "$ARCH"

# Test 1: Fresh install of version 7.4.6
test_fresh_install() {
  out="$(sh "$INSTALLER" -q 7.4.6 2>&1)" || {
    fail "fresh install of 7.4.6" "installer exited non-zero: $out"
    return
  }

  if [ -x "$HOME/pwsh/7.4.6/pwsh" ] && [ -L "$HOME/pwsh/current" ]; then
    link_target="$(readlink "$HOME/pwsh/current")"
    if [ "$link_target" = "$HOME/pwsh/7.4.6" ]; then
      pass "fresh install of 7.4.6 created ~/pwsh/7.4.6 and linked ~/pwsh/current"
    else
      fail "fresh install link target" "expected $HOME/pwsh/7.4.6 but got $link_target"
    fi
  else
    fail "fresh install" "pwsh binary missing or current symlink missing"
  fi
}

# Test 2: Case A - Re-running install for 7.4.6 when already installed and active
test_case_a_idempotency() {
  out="$(sh "$INSTALLER" 7.4.6 2>&1)"
  if printf '%s\n' "$out" | grep -q "already installed and active"; then
    pass "Case A: already installed and active detected correctly"
  else
    fail "Case A: already installed and active" "unexpected output: $out"
  fi
}

# Test 3: Installing a second version (7.4.5) - now 7.4.5 becomes active
test_install_second_version() {
  out="$(sh "$INSTALLER" -q 7.4.5 2>&1)" || {
    fail "install second version 7.4.5" "installer exited non-zero: $out"
    return
  }

  link_target="$(readlink "$HOME/pwsh/current")"
  if [ "$link_target" = "$HOME/pwsh/7.4.5" ] && [ -x "$HOME/pwsh/7.4.5/pwsh" ]; then
    pass "install second version 7.4.5 updated current to 7.4.5"
  else
    fail "install second version" "link target is $link_target"
  fi
}

# Test 4: Case B - Running installer for 7.4.6 when 7.4.5 is active
# Should NOT overwrite current, but advise how to relink
test_case_b_no_overwrite() {
  out="$(sh "$INSTALLER" 7.4.6 2>&1)"
  link_target="$(readlink "$HOME/pwsh/current")"
  if [ "$link_target" = "$HOME/pwsh/7.4.5" ] && printf '%s\n' "$out" | grep -q "ln -sfn \"$HOME/pwsh/7.4.6\" \"$HOME/pwsh/current\""; then
    pass "Case B: 7.4.6 existing while current points to 7.4.5 preserved current and printed relink cmd"
  else
    fail "Case B" "link_target is $link_target, output: $out"
  fi
}

# Test 5: Missing release download error handling (HTTP 404 / non-existent)
test_nonexistent_version() {
  if sh "$INSTALLER" -q 9.9.9 >/dev/null 2>&1; then
    fail "nonexistent version 9.9.9" "installer succeeded when download should have failed"
  else
    # Verify no partial directory left behind
    if [ ! -d "$HOME/pwsh/9.9.9" ]; then
      pass "nonexistent version fails cleanly with no leftover directory"
    else
      fail "nonexistent version cleanup" "partial dir $HOME/pwsh/9.9.9 exists"
    fi
  fi
}

test_fresh_install
test_case_a_idempotency
test_install_second_version
test_case_b_no_overwrite
test_nonexistent_version

printf '\nIntegration test summary: %d run, %d passed, %d failed\n' "$TESTS_RUN" "$TESTS_PASSED" "$TESTS_FAILED"
if [ "$TESTS_FAILED" -ne 0 ]; then
  exit 1
fi
