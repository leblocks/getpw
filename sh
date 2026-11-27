#!/bin/sh
set -eu

# getpw: zero-sudo installer for PowerShell (pwsh) on Linux
# Repository: https://github.com/leblocks/getpw
# URL: https://leblocks.github.io/getpw/sh

VERSION=""
QUIET=0
SHOW_HELP=0

log_info() {
  if [ "$QUIET" -eq 0 ]; then
    printf '%s\n' "$*"
  fi
}

log_err() {
  printf 'getpw error: %s\n' "$*" >&2
}

print_help() {
  cat <<'EOF'
Usage:
  sh [flags] [version]

Flags:
  -h, --help     Show this help message and exit
  -q, --quiet    Suppress banner and informational output

Examples:
  curl -fsSL https://leblocks.github.io/getpw/sh | sh
  curl -fsSL https://leblocks.github.io/getpw/sh | sh -s -- 7.4.6
  ./sh -q 7.4.6
EOF
}

print_banner() {
  if [ "$QUIET" -eq 1 ]; then
    return 0
  fi
  cat <<'EOF'
==================================================
 getpw: zero-sudo installer for PowerShell (Linux)
 https://github.com/leblocks/getpw
==================================================
EOF
}

check_preflight_tools() {
  # Check downloader
  DOWNLOADER=""
  if command -v curl >/dev/null 2>&1; then
    DOWNLOADER="curl"
  elif command -v wget >/dev/null 2>&1; then
    DOWNLOADER="wget"
  else
    log_err "Neither 'curl' nor 'wget' was found on your system."
    log_err "Please install one of them, for example:"
    log_err "  Alpine: apk add curl"
    log_err "  Debian/Ubuntu: apt-get update && apt-get install -y curl"
    log_err "  Fedora/RHEL: dnf install -y curl"
    exit 1
  fi

  # Check tar
  if ! command -v tar >/dev/null 2>&1; then
    log_err "'tar' is required to extract PowerShell archives."
    log_err "Please install tar via your package manager (e.g. apt install tar / apk add tar)."
    exit 1
  fi

  # Check gzip
  if ! command -v gzip >/dev/null 2>&1; then
    log_err "'gzip' is required to extract PowerShell archives."
    log_err "Please install gzip via your package manager (e.g. apt install gzip / apk add gzip)."
    exit 1
  fi
}

detect_platform() {
  OS="$(uname -s 2>/dev/null || echo "unknown")"
  if [ "$OS" != "Linux" ]; then
    log_err "Unsupported operating system: $OS. getpw only supports Linux."
    exit 1
  fi

  ARCH="$(uname -m 2>/dev/null || echo "unknown")"
  case "$ARCH" in
    x86_64|amd64)
      ARCH_TARGET="x64"
      ;;
    aarch64|arm64)
      ARCH_TARGET="arm64"
      ;;
    *)
      log_err "Unsupported architecture: $ARCH. Supported architectures: x64 (x86_64), arm64 (aarch64)."
      exit 1
      ;;
  esac

  # Detect musl vs glibc
  LIBC="glibc"
  if ldd --version 2>&1 | grep -iq "musl"; then
    LIBC="musl"
  elif ls /lib/ld-musl-*.so* /lib64/ld-musl-*.so* >/dev/null 2>&1; then
    LIBC="musl"
  fi
}

fetch_text() {
  url="$1"
  if [ "$DOWNLOADER" = "curl" ]; then
    curl -fsSL "$url"
  else
    wget -qO- "$url"
  fi
}

download_file() {
  url="$1"
  dest="$2"
  if [ "$DOWNLOADER" = "curl" ]; then
    # -f fails on HTTP errors, -sSL handles redirects silently with errors on failure
    curl -fsSL "$url" -o "$dest"
  else
    # wget: check exit code
    wget -q -O "$dest" "$url"
  fi
}

resolve_latest_version() {
  # If GETPW_TEST_RESOLVED_VERSION is set, use it (for offline unit tests)
  if [ -n "${GETPW_TEST_RESOLVED_VERSION:-}" ]; then
    printf '%s\n' "$GETPW_TEST_RESOLVED_VERSION"
    return 0
  fi

  api_url="https://api.github.com/repos/PowerShell/PowerShell/releases/latest"
  raw_tag=""
  
  if json="$(fetch_text "$api_url" 2>/dev/null)"; then
    # Extract "tag_name": "vX.Y.Z"
    raw_tag="$(printf '%s\n' "$json" | sed -n 's/.*"tag_name"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -n 1)"
  fi

  if [ -z "$raw_tag" ]; then
    # Fallback via redirect location from /releases/latest
    redir_url="https://github.com/PowerShell/PowerShell/releases/latest"
    if [ "$DOWNLOADER" = "curl" ]; then
      loc="$(curl -fsSI -o /dev/null -w '%{url_effective}' "$redir_url" 2>/dev/null || true)"
      raw_tag="${loc##*/}"
    fi
  fi

  if [ -z "$raw_tag" ] || [ "$raw_tag" = "latest" ]; then
    log_err "Failed to resolve the latest PowerShell version from GitHub."
    exit 1
  fi

  # Strip leading 'v'
  version="${raw_tag#v}"
  printf '%s\n' "$version"
}

build_asset_name() {
  ver="$1"
  libc="$2"
  arch="$3"
  if [ "$libc" = "musl" ]; then
    printf 'powershell-%s-linux-musl-%s.tar.gz\n' "$ver" "$arch"
  else
    printf 'powershell-%s-linux-%s.tar.gz\n' "$ver" "$arch"
  fi
}

parse_arguments() {
  while [ $# -gt 0 ]; do
    case "$1" in
      -h|--help)
        SHOW_HELP=1
        shift
        ;;
      -q|--quiet)
        QUIET=1
        shift
        ;;
      --)
        shift
        if [ $# -gt 0 ]; then
          VERSION="$1"
          shift
        fi
        ;;
      -*)
        log_err "Unknown option: $1"
        print_help >&2
        exit 1
        ;;
      *)
        if [ -z "$VERSION" ]; then
          VERSION="$1"
        else
          log_err "Unexpected argument: $1"
          exit 1
        fi
        shift
        ;;
    esac
  done
}

main() {
  parse_arguments "$@"

  if [ "$SHOW_HELP" -eq 1 ]; then
    print_help
    exit 0
  fi

  print_banner
  check_preflight_tools
  detect_platform

  # Normalize version: strip leading 'v' if present
  if [ -n "$VERSION" ]; then
    TARGET_VERSION="${VERSION#v}"
  else
    log_info "Resolving latest PowerShell release..."
    TARGET_VERSION="$(resolve_latest_version)"
  fi

  log_info "Target version : $TARGET_VERSION"
  log_info "Detected OS    : Linux"
  log_info "Architecture   : $ARCH_TARGET"
  log_info "C Library      : $LIBC"

  INSTALL_BASE="${HOME}/pwsh"
  TARGET_DIR="${INSTALL_BASE}/${TARGET_VERSION}"
  CURRENT_LINK="${INSTALL_BASE}/current"

  # Case A / Case B check: already installed?
  if [ -x "${TARGET_DIR}/pwsh" ]; then
    if [ -L "$CURRENT_LINK" ] && [ "$(readlink "$CURRENT_LINK" 2>/dev/null || true)" = "$TARGET_DIR" ]; then
      # Case A
      log_info "PowerShell $TARGET_VERSION is already installed and active at $CURRENT_LINK."
      exit 0
    fi

    # Case B
    current_target=""
    if [ -L "$CURRENT_LINK" ]; then
      current_target="$(readlink "$CURRENT_LINK" 2>/dev/null || true)"
    fi

    log_info "PowerShell $TARGET_VERSION is already installed at $TARGET_DIR."
    if [ -n "$current_target" ]; then
      log_info "However, $CURRENT_LINK currently points to: $current_target"
    else
      log_info "However, $CURRENT_LINK does not point to $TARGET_DIR."
    fi
    log_info "To switch active version to $TARGET_VERSION, run:"
    log_info "  ln -sfn \"$TARGET_DIR\" \"$CURRENT_LINK\""
    exit 0
  fi

  ASSET_NAME="$(build_asset_name "$TARGET_VERSION" "$LIBC" "$ARCH_TARGET")"
  
  # Allow overriding download URL base for local integration testing
  BASE_URL="${GETPW_BASE_URL:-https://github.com/PowerShell/PowerShell/releases/download/v${TARGET_VERSION}}"
  DOWNLOAD_URL="${BASE_URL}/${ASSET_NAME}"

  mkdir -p "$INSTALL_BASE"
  TMP_STAGE="${INSTALL_BASE}/.tmp.${TARGET_VERSION}.$$"
  TMP_ARCHIVE="${INSTALL_BASE}/.tmp.${TARGET_VERSION}.$$.tar.gz"

  # Trap cleanup on exit or signals
  cleanup() {
    rm -rf "$TMP_STAGE" "$TMP_ARCHIVE"
  }
  trap cleanup EXIT INT TERM

  mkdir -p "$TMP_STAGE"

  log_info "Downloading $ASSET_NAME..."
  if ! download_file "$DOWNLOAD_URL" "$TMP_ARCHIVE"; then
    log_err "Failed to download $DOWNLOAD_URL"
    log_err "Release $TARGET_VERSION may not exist or does not provide assets for $LIBC-$ARCH_TARGET."
    exit 1
  fi

  log_info "Extracting PowerShell..."
  if ! tar -xzf "$TMP_ARCHIVE" -C "$TMP_STAGE"; then
    log_err "Failed to unpack $ASSET_NAME"
    exit 1
  fi

  if [ ! -f "${TMP_STAGE}/pwsh" ]; then
    log_err "Archive did not contain 'pwsh' binary."
    exit 1
  fi

  chmod +x "${TMP_STAGE}/pwsh"

  # Remove existing destination dir if incomplete
  rm -rf "$TARGET_DIR"
  mv "$TMP_STAGE" "$TARGET_DIR"
  ln -sfn "$TARGET_DIR" "$CURRENT_LINK"

  # Explicitly remove archive
  rm -f "$TMP_ARCHIVE"
  trap - EXIT INT TERM

  log_info ""
  log_info "Successfully installed PowerShell $TARGET_VERSION to $TARGET_DIR"
  log_info "Active symlink updated: $CURRENT_LINK -> $TARGET_DIR"
  log_info ""
  log_info "To run PowerShell immediately:"
  log_info "  $CURRENT_LINK/pwsh"
  log_info ""
  log_info "To add PowerShell to your PATH, add this to ~/.bashrc or ~/.profile:"
  log_info "  export PATH=\"\$HOME/pwsh/current:\$PATH\""
  log_info ""
  log_info "To register pwsh in /etc/shells and set as your login shell (optional, requires sudo):"
  log_info "  sudo sh -c 'grep -qxF \"$CURRENT_LINK/pwsh\" /etc/shells || echo \"$CURRENT_LINK/pwsh\" >> /etc/shells'"
  log_info "  chsh -s \"$CURRENT_LINK/pwsh\""
}

# Only run main if executed directly, not if sourced by unit tests
if [ "${GETPW_SOURCE_ONLY:-0}" -ne 1 ]; then
  main "$@"
fi
