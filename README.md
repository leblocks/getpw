# getpw

[![CI](https://github.com/leblocks/getpw/actions/workflows/ci.yml/badge.svg)](https://github.com/leblocks/getpw/actions/workflows/ci.yml)

> Zero-sudo, strictly POSIX-compliant `/bin/sh` installer for PowerShell (`pwsh`) on Linux.

Published via GitHub Pages at [https://leblocks.github.io/getpw/sh](https://leblocks.github.io/getpw/sh)

## Overview

### What is this?
A simple, zero-sudo PowerShell installer for Linux systems powered by a single POSIX-compliant `/bin/sh` script.

### Why?
As an avid PowerShell user on both Linux and Windows machines, I wanted to provide Linux users with a frictionless, simple way to try and install PowerShell on their systems without requiring root privileges or package manager overhead.

All binaries are downloaded directly from official [PowerShell GitHub Releases](https://github.com/PowerShell/PowerShell/releases).

## Quickstart

### Install latest release
```sh
curl -fsSL https://leblocks.github.io/getpw/sh | sh
```

### Install a specific version
```sh
curl -fsSL https://leblocks.github.io/getpw/sh | sh -s -- 7.4.6
```

### Alternative with wget
```sh
wget -qO- https://leblocks.github.io/getpw/sh | sh
```

### Quick Docker Test
Test in an unprivileged Alpine container (Alpine already includes `wget`, `tar`, and `gzip` out of the box):
```sh
docker run --rm -it alpine:3.23 sh -c "wget -qO- https://leblocks.github.io/getpw/sh | sh"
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

- **AI Disclosure:** AI assistance was utilized in designing, authoring, and verifying this project.
