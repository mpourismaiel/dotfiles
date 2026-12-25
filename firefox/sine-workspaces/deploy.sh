#!/usr/bin/env bash
# Compatibility launcher. This mod is now Foxfold, in its own repository:
# https://github.com/ainurdev/foxfold
#
#   ./deploy.sh [--close] [--setup-sine] <profile-dir>
#
# Hands every argument to deploy.sh in a "foxfold" checkout next to this
# repository. Without one it explains what to do and changes nothing. It never
# downloads anything.
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
FOXFOLD="$(cd "$HERE/../../.." && pwd -P)/foxfold"

if [[ ! -x "$FOXFOLD/deploy.sh" ]] || ! grep -q '"Foxfold"' "$FOXFOLD/mod.entry.json" 2>/dev/null; then
  {
    echo "ERROR: Sine Workspaces is now Foxfold and has its own repository."
    echo "No Foxfold checkout at $FOXFOLD. Nothing was changed."
    echo
    echo "Get it once, then run your command again:"
    printf '  git clone https://github.com/ainurdev/foxfold.git %q\n' "$FOXFOLD"
    echo
    echo "Your workspaces and settings stay. Details:"
    echo "  https://github.com/ainurdev/foxfold#coming-from-sine-workspaces"
  } >&2
  exit 1
fi

# exec keeps the parent process, which --close uses to close the terminal.
exec "$FOXFOLD/deploy.sh" "$@"
