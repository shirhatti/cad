#!/bin/bash
# SessionStart hook: provision the toolchain for Claude Code on the web.
#
# Web sessions start from a fresh container. The inner loop (lint, test,
# check, render, `scad-tools dev`) needs Python deps and the pinned OpenSCAD
# (toolchain.toml), so those are installed before the session starts, with
# the three independent pieces run in parallel:
#   - apt: the GL/X runtime libs the OpenSCAD AppImage expects (ci/Dockerfile)
#   - uv sync, then the OpenSCAD AppImage (mirror download + extract)
#   - `just`, from PyPI's rust-just wheel, so the justfile works here too
# Slicing (OrcaSlicer, its GTK/WebKit/GLU runtime, and the pinned profiles)
# is large and rarely needed in the first minute, so it installs in a
# detached background job; progress goes to $SLICER_LOG.
#
# Idempotent and non-interactive: safe to re-run; skips work already done.
set -euo pipefail

# Only provision the remote (web) container. Local machines manage their own
# toolchain via `just setup` / `just toolchain`.
if [ "${CLAUDE_CODE_REMOTE:-}" != "true" ]; then
  exit 0
fi

cd "${CLAUDE_PROJECT_DIR:-$(dirname "$0")/../..}"
export DEBIAN_FRONTEND=noninteractive
SLICER_LOG=/tmp/scad-tools-slicer-setup.log

# Runtime libs, by the shared object each tool needs (see ci/Dockerfile)
OPENSCAD_PKGS="libegl1 libgl1 libopengl0 libsm6 libice6"
OPENSCAD_LIBS="libEGL.so.1 libOpenGL.so.0 libSM.so.6 libICE.so.6"
SLICER_PKGS="libglu1-mesa libwebkit2gtk-4.1-0"
SLICER_LIBS="libGLU.so.1 libwebkit2gtk-4.1.so.0"

missing_libs() {
  for lib in "$@"; do ldconfig -p | grep -q "$lib" || return 0; done
  return 1
}

# Install from the image's package index first: refreshing it costs seconds
# and is only needed when it's stale enough that pinned .debs 404.
apt_install() {
  apt-get install -y -qq --no-install-recommends "$@" >/dev/null 2>&1 && return 0
  apt-get update -qq >/dev/null 2>&1
  apt-get install -y -qq --no-install-recommends "$@" >/dev/null
}

step() { # name, command...: run, and say how long it took
  local name=$1 start=$SECONDS
  shift
  if "$@"; then echo "  ✓ $name ($((SECONDS - start))s)"; else echo "  ✗ $name failed" >&2; return 1; fi
}

start=$SECONDS
pids=()
if missing_libs $OPENSCAD_LIBS; then
  step "OpenSCAD runtime libs" apt_install $OPENSCAD_PKGS & pids+=($!)
fi
step "Python deps + OpenSCAD" bash -c 'uv sync -q && uv run -q scad-tools toolchain install openscad >/dev/null' & pids+=($!)
if ! command -v just >/dev/null; then
  step "just" bash -c 'uv tool install -q rust-just >/dev/null 2>&1' & pids+=($!)
fi
status=0
for pid in "${pids[@]}"; do wait "$pid" || status=1; done

# Slicer in the background, after the foreground apt run (apt takes a lock)
if ! command -v orca-slicer >/dev/null || missing_libs $SLICER_LIBS || [ ! -d .orca-slicer/resources/profiles ]; then
  nohup setsid bash -c "
    set -e
    $(declare -f missing_libs apt_install)
    missing_libs $SLICER_LIBS && apt_install $SLICER_PKGS
    uv run -q scad-tools toolchain install orcaslicer
    uv run -q scad-tools profiles fetch
    echo 'slicer ready'
  " >"$SLICER_LOG" 2>&1 </dev/null &
  slicer_note=" (OrcaSlicer installing in the background: tail $SLICER_LOG)"
fi

echo "$(openscad --version 2>&1 | head -1); ready in $((SECONDS - start))s${slicer_note:-}"
exit $status
