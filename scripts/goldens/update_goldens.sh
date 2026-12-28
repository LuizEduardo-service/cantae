#!/usr/bin/env bash
# Regenerates test/presentation/goldens/goldens/*.png on Linux, as the CI
# compares them (quality-release QR-10). Windows renders shapes ~1 px apart,
# so the goldens are never made on the host. Needs Docker.
# Usage: scripts/goldens/update_goldens.sh [--check]   (from the repository root)
# --check compares against the committed goldens instead of rewriting them.
set -euo pipefail
image=cantae-goldens:3.47.6
docker image inspect "$image" >/dev/null 2>&1 || docker build -t "$image" scripts/goldens
update=--update-goldens
[[ "${1:-}" == --check ]] && update=
root=$(pwd -W 2>/dev/null || pwd)
# The project is copied inside, so the host's .dart_tool and build stay untouched.
MSYS_NO_PATHCONV=1 docker run --rm \
  -v "$root:/src:ro" \
  -v "$root/test/presentation/goldens/goldens:/out" \
  -e UPDATE="$update" \
  "$image" bash -c '
    set -e
    mkdir /work && cd /src
    tar --exclude=./.dart_tool --exclude=./build --exclude=./android/.gradle -cf - . | tar -xf - -C /work
    cd /work
    flutter pub get >/dev/null
    flutter test $UPDATE test/presentation/goldens
    if [ -n "$UPDATE" ]; then cp test/presentation/goldens/goldens/*.png /out/; fi
  '
