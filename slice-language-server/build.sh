#!/bin/bash

# Cargo and TARGET_DIR resolve from the crate folder.
cd "$(dirname "$0")" || exit 1

# An array of the target triples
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

export CROSS_CONTAINER_OPTS="--platform linux/amd64"

# cross has no Docker image for the Apple and MSVC targets, so they only build
# on their own platform, where cross falls back to the host toolchain.
case "$(uname -s)" in
  Darwin) HOST_OS="apple-darwin" ;;
  MINGW* | MSYS* | CYGWIN*) HOST_OS="pc-windows-msvc" ;;
esac

# The ARM64 Windows target also needs the MSVC ARM64 build tools; this is empty without them.
VSWHERE="/c/Program Files (x86)/Microsoft Visual Studio/Installer/vswhere.exe"
ARM64_TOOLS=$("$VSWHERE" -latest -products '*' -property installationPath   -requires Microsoft.VisualStudio.Component.VC.Tools.ARM64 2> /dev/null)

cargo install cross || exit 1

# Loop through each target and build
for TARGET in "${TARGETS[@]}"; do
  case "$TARGET" in
    *-apple-darwin | *-pc-windows-msvc)
      if [[ "$TARGET" != *-"$HOST_OS" || ("$TARGET" == aarch64-pc-windows-msvc && -z "$ARM64_TOOLS") ]]; then
        echo "Skipping $TARGET: it can't be built on this machine."
        continue
      fi
      # The host toolchain needs the target's standard library.
      rustup target add "$TARGET" || exit 1
      ;;
  esac

  echo "Building for $TARGET..."
  cross build --release --target "$TARGET" --target-dir "$TARGET_DIR" || exit 1
done
