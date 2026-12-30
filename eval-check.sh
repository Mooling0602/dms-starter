#!/usr/bin/env bash
#
# Evaluation check: print the system.build.toplevel derivation path for a host.
# Evaluation only (nix eval), without building or switching the system.
#
# Usage:
#   ./eval-check.sh [hostname]
#
#   hostname   Host directory name under hosts/; defaults to mooling-laptop.
#
# stdout contains only the derivation path, ready for pipelines; prompts and
# errors go to stderr.

set -euo pipefail

DEFAULT_HOST="mooling-laptop"

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$REPO_ROOT"

die() {
  echo "Error: $*" >&2
  exit 1
}

# Only a host with both its module and its target metadata is selectable.
available_hosts() {
  local d
  for d in hosts/*/; do
    [ -f "$d/default.nix" ] && [ -f "$d/meta.nix" ] || continue
    basename "$d"
  done
}

[ "$#" -le 1 ] || die "Too many arguments: $* (usage: $(basename "$0") [hostname])"

[ -d hosts ] || die "Missing hosts/ in the repository root; cannot enumerate hosts."

# Treat an explicitly passed empty string, such as one from an undefined
# variable, as an error instead of falling back to the default host: otherwise
# the check could silently succeed after validating another host's configuration.
if [ "$#" -eq 0 ]; then
  HOST="$DEFAULT_HOST"
else
  HOST="$1"
  [ -n "$HOST" ] || die "Hostname must not be empty (usage: $(basename "$0") [hostname])."
fi

if [[ ! "$HOST" =~ ^[a-zA-Z0-9_-]+$ ]] || [ ! -f "hosts/$HOST/default.nix" ] || [ ! -f "hosts/$HOST/meta.nix" ]; then
  die "Host '${HOST}' is missing its module or platform metadata. Available hosts: $(
    available_hosts | tr '\n' ' '
  )"
fi

command -v nix >/dev/null 2>&1 || die "nix command not found."

dir=$(nix eval --raw --impure --expr "(import ./platforms).\${(import ./hosts/$HOST/meta.nix).system}")
ref=.
if [ "$dir" != . ]; then
  [ -f "$dir/flake.nix" ] || die "Missing platform entry: $dir/flake.nix"
  ref=".?dir=$dir"
fi

# --raw omits the trailing newline, so add one here for natural terminal output
# and line-oriented consumers; $(...) still strips it when exact bytes are needed.
nix eval --no-update-lock-file --raw "${ref}#nixosConfigurations.${HOST}.config.system.build.toplevel.drvPath"
echo
