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

# Match the host enumeration rule in flake-file.nix: hosts/<name>/ must be a
# directory containing default.nix. Without default.nix, the flake produces no
# nixosConfiguration for that host, so it is not valid here either.
available_hosts() {
  local d
  for d in hosts/*/; do
    [ -f "$d/default.nix" ] || continue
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

if [ ! -f "hosts/$HOST/default.nix" ]; then
  die "Host '${HOST}' does not exist (missing hosts/${HOST}/default.nix). Available hosts: $(
    available_hosts | tr '\n' ' '
  )"
fi

command -v nix >/dev/null 2>&1 || die "nix command not found."

# --raw omits the trailing newline, so add one here for natural terminal output
# and line-oriented consumers; $(...) still strips it when exact bytes are needed.
nix eval --raw ".#nixosConfigurations.${HOST}.config.system.build.toplevel.drvPath"
echo
