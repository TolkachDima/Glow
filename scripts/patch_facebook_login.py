#!/usr/bin/env python3
"""Select Facebook's app-local W3C key path for every caller."""

import sys
from pathlib import Path


OFFSET = 0x1FC5260
BEFORE = bytes.fromhex("ffc301d1f40301aaf90300aa")
AFTER = bytes.fromhex("ffc301d1f4031faaf90300aa")


def main() -> None:
    if len(sys.argv) != 2:
        raise SystemExit(f"usage: {Path(sys.argv[0]).name} FBSharedFramework")

    framework = Path(sys.argv[1])
    with framework.open("r+b") as binary:
        binary.seek(OFFSET)
        actual = binary.read(len(BEFORE))
        if actual != BEFORE:
            raise SystemExit(
                f"unexpected bytes at 0x{OFFSET:x}: {actual.hex()} (expected {BEFORE.hex()})"
            )
        binary.seek(OFFSET)
        binary.write(AFTER)
        binary.flush()
        binary.seek(OFFSET)
        if binary.read(len(AFTER)) != AFTER:
            raise SystemExit("patch verification failed")


if __name__ == "__main__":
    main()
