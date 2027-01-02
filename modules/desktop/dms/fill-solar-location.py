"""Fill only a missing coordinate pair in an existing DMS location schedule."""

import json
import os
from pathlib import Path
import stat
import sys
import tempfile


def fill_location(seed, session):
    before = session.lstat()
    if not stat.S_ISREG(before.st_mode) or before.st_nlink != 1 or not os.access(session, os.W_OK):
        return
    data = json.loads(session.read_bytes())
    if not (
        isinstance(data, dict)
        and data.get("themeModeAutoEnabled") is True
        and data.get("themeModeAutoMode") == "location"
        and data.get("nightModeUseIPLocation", False) is False
        and data.get("latitude", 0) == 0
        and data.get("longitude", 0) == 0
    ):
        return

    defaults = json.loads(seed.read_bytes())
    for key in ("latitude", "longitude"):
        data[key] = defaults[key]

    # Publish a complete file or leave the original untouched. Avoid replacing
    # a newer session if the shell saved state while activation was running.
    fd, name = tempfile.mkstemp(dir=session.parent)
    path = Path(name)
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as tmp:
            json.dump(data, tmp, ensure_ascii=False, indent=2, allow_nan=False)
            tmp.write("\n")
        current = session.lstat()
        if os.path.samestat(before, current) and before.st_ctime_ns == current.st_ctime_ns:
            path.replace(session)
    finally:
        path.unlink(missing_ok=True)


if __name__ == "__main__":
    try:
        fill_location(*map(Path, sys.argv[1:]))
    except (OSError, ValueError, RecursionError):
        print("DMS: could not fill the missing location, leaving the session unchanged.", file=sys.stderr)
