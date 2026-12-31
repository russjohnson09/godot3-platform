#!/bin/sh
# Reproduce the CI visual-diff capture locally: the PNGs land in the
# committed baseline dir (godot/screenshots/gamehat/) and are
# byte-identical to what visual.yml produces, because they come out
# of the same pinned image (llvmpipe + pinned FreeType). Use this to
# regenerate baselines before pushing a deliberate UI change.
#
# Mirrors the visual.yml steps exactly:
#   1. Pull the GHCR image main publishes; fall back to a local build
#      of Dockerfile.visual when it is missing (or VISUAL_BUILD_IMAGE=1).
#   2. docker run the image - its ENTRYPOINT is capture-screenshots.sh.
#
# For a quick layout check that does NOT touch the baselines, run
# scripts/capture-screenshots.sh --local natively instead.
set -eu

# Git Bash path conversion would rewrite container paths like /work.
export MSYS_NO_PATHCONV=1

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# Docker Desktop wants a Windows-style mount source (D:/...) - pwd -W
# gives one under MSYS; on POSIX it just echoes the path back.
ROOT_HOST="$(cd "$ROOT" && (pwd -W 2>/dev/null || pwd))"
IMAGE="${VISUAL_IMAGE:-ghcr.io/russjohnson09/godot3-platform/visual:latest}"

# Same image the PR job uses; build it ourselves when GHCR has no
# copy yet or when asked to test a Dockerfile.visual edit.
if [ "${VISUAL_BUILD_IMAGE:-0}" = "1" ] || ! docker pull "$IMAGE"; then
    docker build -f "$ROOT_HOST/Dockerfile.visual" -t "$IMAGE" "$ROOT_HOST"
fi

docker run --rm -v "$ROOT_HOST:/work" "$IMAGE"
