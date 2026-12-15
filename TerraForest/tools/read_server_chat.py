# SPDX-License-Identifier: 0BSD
"""Show accepted public messages from the host's rotating TerraForest logs."""
import argparse
from collections import deque
import json
import os
from pathlib import Path
import sys
import unicodedata


def single_line(value):
    # Match the game's chat filter, including its support for nonbreaking spaces.
    return isinstance(value, str) and bool(value) and all(
        char.isprintable() or unicodedata.category(char) == "Zs" for char in value
    )


def messages(lines, player="", reports=False):
    player = player.casefold()
    kind = "session.report" if reports else "session.chat"
    for line in lines:
        if not line.startswith("PLAYER_ACTION ") or kind not in line:
            continue
        try:
            event = json.loads(line.removeprefix("PLAYER_ACTION "))
            if not isinstance(event, dict) or event.get("event") != kind:
                continue
            row = event["details"]
            name, body, utc = row["name"], row["text"], row["utc"]
            if not all(single_line(s) for s in (name, body, utc)):
                continue
            if player and name.casefold() != player:
                continue
            if not all(type(n) is int for n in (row["view"], event["pid"], event["elapsed_ms"])):
                continue
            if reports:
                context = row.get("context")
                if not single_line(context) or type(row.get("local_view")) is not int:
                    continue
                body += f"  [local view {row['local_view']} · {context}]"
            yield (f"{utc}  {name}  {body}  "
                   f"[view {row['view']} · pid {event['pid']} · {event['elapsed_ms']} ms]")
        except (KeyError, TypeError, ValueError, RecursionError):
            continue  # The latest record may still be in the process of being written.


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--reports", action="store_true", help="Show private F1 reports and their context only")
    parser.add_argument("--player", default="", help="Exact displayed player name, ignoring case")
    parser.add_argument("--limit", type=int, default=100, help="Most recent matching lines to display")
    parser.add_argument("--log", type=Path, help="A specific host log instead of the Windows game logs")
    args = parser.parse_args(argv)
    if not 1 <= args.limit <= 5000:
        parser.error("--limit must be between 1 and 5000")
    recent = deque(maxlen=args.limit)
    try:
        if args.log:
            files = [args.log]
        else:
            if "APPDATA" not in os.environ:
                parser.error("Use --log with the host's Godot log file on this system")
            folder = Path(os.environ["APPDATA"]) / "Godot/app_userdata/TerraForest/logs"
            files = sorted(folder.glob("godot*.log"), key=lambda p: p.stat().st_mtime_ns)
        for path in files:
            with path.open(encoding="utf-8-sig", errors="replace") as stream:
                recent.extend(messages(stream, args.player, args.reports))
    except OSError as error:
        print(f"Could not read the host logs. {error}", file=sys.stderr)
        return 1
    label = "private reports" if args.reports else "public chat messages"
    print("\n".join(recent) or f"No matching {label} in {len(files)} log files.")
    return 0


if __name__ == "__main__":
    sys.stdout.reconfigure(errors="backslashreplace")
    raise SystemExit(main())
