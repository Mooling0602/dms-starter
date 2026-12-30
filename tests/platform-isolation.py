"""Exercise both writers on a disposable, non-Git copy of the staged tree."""

import json
from pathlib import Path
import subprocess
import tempfile


def check(root):
    entries = {".": root, ".?dir=platforms/aarch64-linux": root / "platforms/aarch64-linux"}
    files = [directory / name for directory in entries.values() for name in ("flake.nix", "flake.lock")]
    original = {path: path.read_bytes() for path in files}

    def verify(*args):
        subprocess.run(["nix", *args], cwd=root, check=True)
        for path, content in original.items():
            if path.read_bytes() != content:
                raise RuntimeError(f"Unexpected content in {path.relative_to(root)} after nix {args}")

    for ref, directory in entries.items():
        # Drift in each entry must be repaired without touching the other one.
        flake = directory / "flake.nix"
        flake.write_bytes(original[flake] + b"\n")
        verify("run", "--offline", "--no-update-lock-file", ref + "#write-flake")

        lock = directory / "flake.lock"
        graph = json.loads(original[lock])
        inputs = graph["nodes"][graph["root"]]["inputs"]
        inputs["unused-test-input"] = inputs["nixpkgs"]
        lock.write_text(json.dumps(graph))
        verify("flake", "lock", "--offline", ref)


if __name__ == "__main__":
    with tempfile.TemporaryDirectory() as tmp:
        subprocess.run(
            ["git", "checkout-index", "--all", f"--prefix={tmp}/"],
            cwd=Path(__file__).resolve().parents[1],
            check=True,
        )
        check(Path(tmp))
