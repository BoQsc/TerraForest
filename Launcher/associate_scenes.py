# SPDX-License-Identifier: 0BSD
"""Install a per-user Explorer action, or handle an explicit scene double-click."""

import ctypes
import os
from pathlib import Path
import shutil
import subprocess
import sys
import winreg


def scene_command(editor, scene):
    scene = Path(scene).resolve(strict=True)
    if scene.suffix.lower() != ".tscn":
        # Preserve ordinary file opens through the legacy godot.cmd application.
        return [editor, str(scene)]
    for folder in scene.parents:
        if (folder / "project.godot").is_file():
            return [editor, "--editor", "--path", str(folder),
                    "res://" + scene.relative_to(folder).as_posix()]
    raise ValueError(f"No project.godot found above {scene}")


def find_editor(explicit):
    steam = Path(os.environ["ProgramFiles(x86)"]) / "Steam/steamapps/common/Godot Engine"
    candidates = [explicit] if explicit else [
        os.getenv("GODOT_EXE"), shutil.which("godot.exe"), steam / "Godot Engine.exe",
        steam / "godot.windows.opt.tools.64.exe"]
    for candidate in candidates:
        if candidate:
            path = Path(candidate).resolve()
            if path.suffix.lower() == ".exe" and path.is_file():
                return path
    raise ValueError("Drag the Godot editor .exe onto the association shortcut to select it.")


def read(key, name=""):
    try:
        with winreg.OpenKey(winreg.HKEY_CURRENT_USER, key) as handle:
            return winreg.QueryValueEx(handle, name)[0]
    except FileNotFoundError:
        return None


def register(key, value, name="", kind=winreg.REG_SZ):
    with winreg.CreateKey(winreg.HKEY_CURRENT_USER, key) as handle:
        winreg.SetValueEx(handle, name, 0, kind, value)


def install(editor):
    pythonw = Path(sys.executable).with_name("pythonw.exe").resolve(strict=True)
    handler = Path(os.environ["LOCALAPPDATA"]) / "TerraForest" / "associate_scenes.py"
    handler.parent.mkdir(parents=True, exist_ok=True)
    shutil.copyfile(__file__, handler)
    command = f'"{pythonw}" -I "{handler}" --open "{editor}" "%1"'
    classes = "Software\\Classes\\"
    prog = "TerraForest.GodotScene"
    action = r"\shell\open\command"
    register(classes + prog, "Godot Scene")
    register(classes + prog + r"\DefaultIcon", f'"{editor}",0')
    register(classes + prog + action, command)
    register(classes + prog + r"\Application", "Godot Scene", "ApplicationName")
    verb = classes + r"SystemFileAssociations\.tscn\shell\TerraForestEdit"
    register(verb, "Open in Godot Editor")
    register(verb + r"\command", command)
    register(classes + r".tscn\OpenWithProgids", b"", prog, winreg.REG_NONE)
    register(classes + ".tscn", prog)
    choice = read(r"Software\Microsoft\Windows\CurrentVersion\Explorer\FileExts\.tscn\UserChoice", "ProgId")
    # Windows protects UserChoice. Upgrade only the known pass-through shim.
    if choice == r"Applications\godot.cmd":
        key = classes + choice + action
        current = read(key) or ""
        if current == r'"C:\ProgramData\Godot\bin\godot.cmd" "%1"' or f'"{handler}" --open ' in current:
            register(key, command)
    ctypes.windll.shell32.SHChangeNotify(0x08000000, 0, None, None)
    result = ctypes.create_unicode_buffer(32768)
    size = ctypes.c_uint(len(result))
    ctypes.windll.shlwapi.AssocQueryStringW(0, 1, ".tscn", "open", result, ctypes.byref(size))
    print("Registered Godot Scene for", editor)
    if result.value == command:
        print("Verified Windows uses this action for .tscn files.")
    else:
        print("Right-click a .tscn file > Open with > Choose another app > Godot Scene > Always.")


if __name__ == "__main__":
    if sys.argv[1:2] == ["--open"]:
        try:
            subprocess.Popen(scene_command(*sys.argv[2:]))
        except (OSError, ValueError) as error:
            ctypes.windll.user32.MessageBoxW(None, str(error), "Cannot open scene", 16)
    else:
        try:
            install(find_editor(sys.argv[1] if len(sys.argv) > 1 else None))
        except (OSError, ValueError) as error:
            sys.exit(str(error))
