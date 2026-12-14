# SPDX-License-Identifier: 0BSD
from contextlib import redirect_stdout
from io import StringIO
import json
import os
from pathlib import Path
from tempfile import TemporaryDirectory
import unittest
from unittest.mock import patch

import read_server_chat as chat


def action(name, text, event="session.chat"):
    details = dict(name=name, text=text, utc="2026-12-14T18:11:20Z", view=7)
    return "PLAYER_ACTION " + json.dumps(dict(event=event, details=details, pid=42, elapsed_ms=120)) + "\n"


class HostChat(unittest.TestCase):
    def test_only_complete_public_messages(self):
        lines = [
            action("Fern", "session.chat", "game.message"),
            action("Fern", "line\nbreak"),
            action("Fern", "line\u2028break"),
            action("Fern", "\x1b[2J"),
            action("Fern", 'Я\u00a0тут! "session.chat"'),
            'PLAYER_ACTION {"event":"session.chat","details":null}\n',
            'PLAYER_ACTION {"event":"session.chat",',
        ]
        self.assertEqual(list(chat.messages(lines)), [
            '2026-12-14T18:11:20Z  Fern  Я\u00a0тут! "session.chat"  [view 7 · pid 42 · 120 ms]'
        ])

    def test_most_recent_matching_display_names_across_rotation(self):
        with TemporaryDirectory() as home, patch.dict(os.environ, APPDATA=home):
            folder = Path(home) / "Godot/app_userdata/TerraForest/logs"
            folder.mkdir(parents=True)
            old = folder / "godot2026-12-14T19.10.03.log"
            old.write_text(action("Fern", "first") + action("Fern", "second"), encoding="utf-8-sig")
            os.utime(old, (1000, 1000))
            new = folder / "godot.log"
            new.write_text(action("Fern", "third") + action("Fern 2", "fourth"), encoding="utf-8")
            output = StringIO()
            with redirect_stdout(output):
                self.assertEqual(chat.main(["--player", "fErN", "--limit", "2"]), 0)
            self.assertEqual(output.getvalue().splitlines(), list(chat.messages([
                action("Fern", "second"), action("Fern", "third")
            ])))


if __name__ == "__main__":
    unittest.main()
