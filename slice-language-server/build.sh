#!/bin/bash

# Cargo and TARGET_DIR resolve from the crate folder.
cd "$(dirname "$0")" || exit 1

# The target triples we ship; keep these in sync with '.github/workflows/vsix.yml'.
TARGETS=(
  "x86_64-apple-darwin"
  "aarch64-apple-darwin"
  "x86_64-unknown-linux-gnu"
  "aarch64-unknown-linux-gnu"
  "x86_64-pc-windows-msvc"
  "aarch64-pc-windows-msvc"
)

# The extension packages the binaries from its own server/target folder.
TARGET_DIR=../vscode-extension/server/target

# Prints why this machine can't build the given target, or prints nothing if it can.
why_not() {
  case "$1" in
    *-linux-gnu) docker info &> /dev/null || echo "Docker isn't running" ;;
    *-apple-darwin) [[ "$OSTYPE" == darwin* ]] || echo "it only builds on macOS" ;;
    *-windows-msvc)
      [[ "$OSTYPE" == msys || "$OSTYPE" == cygwin ]] || { echo "it only builds on Windows"; return; }
      local vswhere="$(cygpath -F 42)/Microsoft Visual Studio/Installer/vswhere.exe" # 42 = Program Files (x86)
      [[ "$1" != aarch64-* || -n $("$vswhere" -latest -products '*' -property installationPath \
        -requires Microsoft.VisualStudio.Component.VC.Tools.ARM64 2> /dev/null) ]] ||
        echo "the MSVC ARM64 build tools aren't installed" ;;
  esac
}

# Install the cargo 'cross' tool if it isn't already installed.
export CROSS_CONTAINER_OPTS="--platform linux/amd64"
command -v cross > /dev/null || cargo install cross || exit 1

for TARGET in "${TARGETS[@]}"; do
  # Check if this target should be skipped for the machine we're running on.
  REASON=$(why_not "$TARGET")
  if [[ -n "$REASON" ]]; then
    echo "Skipping '$TARGET' because $REASON."
    continue
  fi

  # cross builds the Linux targets in Docker; the rest build natively and need the target's standard library.
  echo "Building for $TARGET..."
  [[ "$TARGET" == *-linux-gnu ]] && CARGO=cross || { CARGO=cargo; rustup target add "$TARGET"; }
  $CARGO build --release --target "$TARGET" --target-dir "$TARGET_DIR" || STATUS=1
done

exit "${STATUS:-0}"
