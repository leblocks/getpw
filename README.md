# getpw

[![CI](https://github.com/leblocks/getpw/actions/workflows/ci.yml/badge.svg)](https://github.com/leblocks/getpw/actions/workflows/ci.yml)

> Zero-sudo, strictly POSIX-compliant `/bin/sh` installer for PowerShell (`pwsh`) on Linux.

Published at [https://getshell.pw/sh](https://getshell.pw/sh) (also available via GitHub Pages at [https://leblocks.github.io/getpw/sh](https://leblocks.github.io/getpw/sh))

## Overview

### What is this?
A simple, zero-sudo PowerShell installer for Linux systems powered by a single POSIX-compliant `/bin/sh` script.

### Why?
As an avid PowerShell user on both Linux and Windows machines, I wanted to provide Linux users with a frictionless, simple way to try and install PowerShell on their systems without requiring root privileges or package manager overhead.

All binaries are downloaded directly from official [PowerShell GitHub Releases](https://github.com/PowerShell/PowerShell/releases).

## Quickstart

### Install latest release
```sh
curl -fsSL https://getshell.pw/sh | sh
```

### Verify before running
```sh
curl -fsSLO https://getshell.pw/sh          # 1. Download
less sh                                     # 2. Inspect
curl -fsSLO https://getshell.pw/sh.sha256 && sha256sum -c sh.sha256  # 3. Verify
sh ./sh                                     # 4. Run
```

Pass `--verify-checksum` (or set `GETPW_VERIFY_CHECKSUM=1`) to also verify the downloaded PowerShell archive against the official `hashes.sha256` from `PowerShell/PowerShell` releases.

Audit links: [Script source (`docs/sh`)](https://github.com/leblocks/getpw/blob/main/docs/sh) · [Commit history](https://github.com/leblocks/getpw/commits/main/docs/sh) · [CI status](https://github.com/leblocks/getpw/actions/workflows/ci.yml)

### Install a specific version
```sh
curl -fsSL https://getshell.pw/sh | sh -s -- 7.4.6
```

### Alternative with wget
```sh
wget -qO- https://getshell.pw/sh | sh
```

### Quick Docker Tests
Try it in a throwaway container without touching your host (installs and drops directly into `pwsh`):

> [!NOTE]
> **Why are `icu-libs` and `libstdc++` needed?**  
> PowerShell is built on .NET Core. Minimal container images strip native shared libraries to reduce image size:
> - **`icu-libs` / `libicu`**: Provides Unicode and globalization support. Without it, .NET runtime initialization halts on Linux.
> - **`libstdc++`**: Required by .NET Core native C++ runtime components (already included by default in Debian/Ubuntu, but missing in Alpine).

**Alpine Linux:**
```sh
docker run --rm -it alpine:3.23 sh -c "apk add --no-cache icu-libs libstdc++ && wget -qO- https://getshell.pw/sh | sh && ~/pwsh/current/pwsh"
```

**Debian:**
```sh
docker run --rm -it debian:bookworm-slim sh -c "apt-get update -qq && apt-get install -y -qq curl ca-certificates libicu72 && curl -fsSL https://getshell.pw/sh | sh && ~/pwsh/current/pwsh"
```

**Ubuntu:**
```sh
docker run --rm -it ubuntu:24.04 sh -c "apt-get update -qq && apt-get install -y -qq curl ca-certificates libicu74 && curl -fsSL https://getshell.pw/sh | sh && ~/pwsh/current/pwsh"
```

---

## Features

- **Zero-Sudo Execution:** Installs entirely inside `${HOME}/pwsh/<version>` without needing root or modifying system-level directories.
- **Active Symlink:** Automatically configures `${HOME}/pwsh/current` pointing to the active installation.
- **Strict POSIX `/bin/sh`:** Zero bashisms. Verified with `shellcheck -s sh` and tested across `ash` (Alpine), `dash` (Debian), and `bash` (Ubuntu).
- **Architecture & Libc Detection:** Automatically selects the correct official release asset for:
  - `glibc` + `x64`
  - `glibc` + `arm64`
  - `musl` + `x64`
  - `musl` + `arm64`
- **Optional Checksum Verification:** Supports `--verify-checksum` / `GETPW_VERIFY_CHECKSUM=1` to verify downloaded PowerShell archives against official `hashes.sha256` using `sha256sum`, `shasum -a 256`, or `openssl dgst -sha256`.
- **Idempotency & Safety:**
  - If `<version>` is already installed and active at `~/pwsh/current`, skips re-downloading and exits cleanly.
  - If `<version>` is installed while `~/pwsh/current` points to another version, preserves the current link and displays the manual command to switch.
  - Atomic moves and cleanup traps prevent partial or broken directories on failures.

---

## Post-Install Usage

### Running PowerShell
Run directly:
```sh
~/pwsh/current/pwsh
```

### Adding to PATH
Add to `~/.bashrc`, `~/.zshrc`, or `~/.profile`:
```sh
export PATH="$HOME/pwsh/current:$PATH"
```

### Set as Default Login Shell (Optional, requires sudo)
```sh
sudo sh -c 'grep -qxF "$HOME/pwsh/current/pwsh" /etc/shells || echo "$HOME/pwsh/current/pwsh" >> /etc/shells'
chsh -s "$HOME/pwsh/current/pwsh"
```

---

## Development & Testing

This project uses [`just`](https://github.com/casey/just) with cross-platform PowerShell recipes.

```sh
# Lint all shell scripts
just lint

# Run offline unit tests across Alpine, Debian, and Ubuntu containers
just test-unit

# Run end-to-end integration tests across containers
just test-integration

# Run all checks (lint + tests)
just check
```


---

## Disclosures

- **Affiliation:** Independent community project; not affiliated with, endorsed by, or sponsored by Microsoft or the PowerShell team.
- **AI Disclosure:** AI assistance was utilized in designing, authoring, and verifying this project.
