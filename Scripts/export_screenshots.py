#!/usr/bin/env python3
"""Copies the named screenshots out of an .xcresult bundle.

The UI tests attach screenshots named like "03-task-editor". This writes each one to
<output>/task-editor.png, scaled down for the README.

usage: export_screenshots.py <result.xcresult> <output directory>
"""

import json
import pathlib
import re
import subprocess
import sys
import tempfile

MAX_DIMENSION = 1400


def main() -> int:
    if len(sys.argv) != 3:
        print(__doc__)
        return 2
    result, output = pathlib.Path(sys.argv[1]), pathlib.Path(sys.argv[2])
    output.mkdir(parents=True, exist_ok=True)

    with tempfile.TemporaryDirectory() as scratch:
        subprocess.run(
            ["xcrun", "xcresulttool", "export", "attachments", "--path", str(result), "--output-path", scratch],
            check=True,
            stdout=subprocess.DEVNULL,
        )
        manifest = json.loads((pathlib.Path(scratch) / "manifest.json").read_text())

        written = []
        for test in manifest:
            for attachment in test.get("attachments", []):
                # Xcode appends an index and a UUID to the name the test gave the attachment.
                match = re.match(r"\d\d-([a-z-]+?)(?:_\d+_[0-9A-F-]+)?\.png$", attachment.get("suggestedHumanReadableName", ""))
                if not match:
                    continue
                target = output / f"{match.group(1)}.png"
                source = pathlib.Path(scratch) / attachment["exportedFileName"]
                subprocess.run(
                    ["sips", "-Z", str(MAX_DIMENSION), str(source), "--out", str(target)],
                    check=True,
                    stdout=subprocess.DEVNULL,
                )
                written.append(target.name)

    if not written:
        print("No named screenshots found in", result)
        return 1
    print("Wrote", ", ".join(sorted(written)), "to", output)
    return 0


if __name__ == "__main__":
    sys.exit(main())
