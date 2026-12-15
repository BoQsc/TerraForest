# SPDX-License-Identifier: 0BSD
"""Audit tracked and new source files in both Godot projects for runner bypasses."""
import ast
import os
from pathlib import Path
import re
import subprocess
import sys
import unittest


ROOT = Path(__file__).resolve().parents[2]
TOOLS = "TerraForest/tools/"
ENGINE = re.compile(r"godot(?!_process|_check\.py)|\bengine\b|terraforest\.exe|"
                    r"--(?:headless|display-driver|path|script|main-pack|windowed|fullscreen|editor)\b", re.I)
SPAWN = re.compile(r"(?:subprocess\.(?:run|call|Popen|check_call|check_output|getoutput|getstatusoutput)"
                   r"|os\.(?:system|startfile|popen|spawn\w+|exec\w+)|asyncio\.create_subprocess_\w+"
                   r"|.*\.(?:CreateProcess|ShellExecute)[AW]?)$")
# Host-side automation runs outside Godot's restricted desktop. Catch direct
# cursor writes even in a tool that never starts the engine itself.
DESKTOP_INPUT = re.compile(
    r"\b(?:Set(?:Physical)?CursorPos|ClipCursor|mouse_event|SendInput|keybd_event|SendKeys|"
    r"SetForegroundWindow|SetActiveWindow|BringWindowToTop|SwitchToThisWindow|AppActivate|"
    r"SwitchDesktop|SetThreadDesktop|AttachThreadInput|BlockInput|RegisterHotKey|"
    r"SetWindowsHookEx[AW]?|RegisterRawInputDevices|Get(?:AsyncKeyState|KeyState|KeyboardState)|"
    r"pyautogui\.(?:(?:move|drag)(?:To|Rel)?|press|hotkey|write|typewrite|keyDown|keyUp)|"
    r"keyboard\.(?:hook|on_press|on_release|add_hotkey|read_key|is_pressed|send|press))\s*\(", re.I)
# Only the final human play action may use the interactive desktop in these files.
PLAY = {
    "run.py": "details['command']", "launch_vehicle_demo.py": "executable",
    "launch_recipe_playtest.py": "command", "play_pushed.py": "command",
    "play_spikes.py": "cmd", "playtest.py": "command", "run_generation_lab.py": "command",
}
# The asset source archive has a hash recorded in credits. Preserve only its
# literal headless import with no driver override or trailing options.
ARCHIVED_IMPORT = "TerraForest/addons/characters/runtime/px9/source/validation/initialize_native_cache.py"


def python_violations(path, source):
    tree = ast.parse(source, filename=path)
    aliases, definitions, scope = {}, {}, {}
    for node in ast.walk(tree):
        context = node if isinstance(node, (ast.FunctionDef, ast.AsyncFunctionDef)) else scope.get(node)
        for child in ast.iter_child_nodes(node):
            scope[child] = context
        if isinstance(node, (ast.ImportFrom, ast.Import)):
            prefix = node.module + "." if isinstance(node, ast.ImportFrom) and node.module else ""
            for name in node.names:
                aliases[name.asname or name.name] = prefix + name.name
        if isinstance(node, ast.Assign):
            for target in node.targets:
                if isinstance(target, ast.Name):
                    definitions.setdefault(context, {}).setdefault(target.id, []).append(node.value)

    def qualified(expr):
        base, dot, member = ast.unparse(expr).partition(".")
        return aliases.get(base, base) + dot + member

    def engine(expr, seen):
        if isinstance(expr, ast.Name) and expr.id in values and expr.id not in seen:
            return any(engine(v, seen | {expr.id}) for v in values[expr.id])
        if isinstance(expr, (ast.Tuple, ast.List)) and expr.elts:
            first = ast.unparse(expr.elts[0])
            if first in ("sys.executable", "'git'", "'taskkill'"):
                return False
            if first in ("'powershell'", "'powershell.exe'"):
                return bool(re.search(r"(?i)(?:start-process|& )[^\n]*(?:godot|terraforest\.exe)", ast.unparse(expr)))
            if engine(expr.elts[0], seen):
                return True
        if isinstance(expr, ast.BinOp) and engine(expr.left, seen):
            return True
        return bool(ENGINE.search(ast.unparse(expr)))

    manual = PLAY.get(path.removeprefix(TOOLS)) if path.startswith(TOOLS) else None
    for node in ast.walk(tree):
        if isinstance(node, ast.Constant) and node.value == "--attended":
            if path not in (TOOLS + "test_godot_launch_policy.py", TOOLS + "check_focus_desktop.py"):
                yield node.lineno
        if isinstance(node, ast.Constant) and node.value == "--visible-render":
            if path not in {TOOLS + v for v in ("test_godot_launch_policy.py", "run_godot_check.py", "run_material_cluster_lab.py",
                                               "run_walking_lab.py", "test_walking_performance.py")}:
                yield node.lineno
        if not isinstance(node, ast.Call):
            continue
        func = qualified(node.func)
        if DESKTOP_INPUT.search(func + "("):
            owner = getattr(scope[node], "name", "")
            probe = (path == TOOLS + "test_isolated_render_process.py" and owner == "probe"
                     and ast.unparse(node) in ("user.ClipCursor(C.byref(bounds))", "user.SetCursorPos(x, y)"))
            attended = (path == TOOLS + "check_focus_desktop.py" and owner == "alt_tab"
                        and func == "desktop.keybd_event" and "if not args.attended:" in source)
            if not (probe or attended):
                yield node.lineno
        if path == TOOLS + "godot_process.py":
            continue
        if any(k.arg == "isolated_render" and "False" in ast.unparse(k.value) for k in node.keywords):
            if path not in {TOOLS + v for v in ("check_focus_desktop.py", "check_frame_trace_world.py",
                    "coop_two_computer.py", "play_checkpoint.py", "profile_runtime.py",
                    "review_grid_preference.py", "run_godot_check.py")}:
                yield node.lineno
        args = node.args
        if func.endswith(".launch") and args:
            func, args = qualified(args[0]), args[1:]
        values = {**definitions.get(None, {}), **definitions.get(scope[node], {})}
        if not SPAWN.fullmatch(func) and not any(
                SPAWN.fullmatch(qualified(value)) for value in values.get(func, [])):
            continue
        command = args[0] if args else next((k.value for k in node.keywords if k.arg == "args"), None)
        if command is None:
            continue
        text = ast.unparse(command)
        if manual and (text == manual or text.startswith("[" + manual + ",")):
            manual = None
            continue
        if path == ARCHIVED_IMPORT and text == "['godot', '--headless', '--editor', '--path', str(root), '--import']":
            continue
        if engine(command, set()):
            yield node.lineno


def violations(path, source):
    suffix = Path(path).suffix.lower()
    if suffix in (".py", ".pyw"):
        yield from python_violations(path, source)
        return
    for number, line in enumerate(source.splitlines(), 1):
        stripped = line.strip()
        if not stripped or stripped.startswith(("#", "//", "rem ", "throw ")):
            continue
        if suffix != ".gd" and DESKTOP_INPUT.search(line):
            yield number
            continue
        if suffix in (".ps1", ".psm1", ".cs") and re.search(r"(?i)\bCursor\]?(?:::|\.)Position\s*=", line):
            yield number
            continue
        if suffix == ".gd":
            if not re.search(r"\bOS\s*\.\s*(?:execute(?:_with_pipe)?|create_process|create_instance)\s*\(", line):
                continue
            if re.search(r'OS\.\w+\("(?:git|py\.exe|python\.exe)"', line):
                continue
            if path == "TerraForest/addons/world_runtime/check_process.gd":
                continue
            if path == "Launcher/launcher.gd" and stripped in (
                    "game_pid = OS.create_process(engine, args)",
                    "return OS.create_process(command[0],command.slice(1),false)",
                    "var code := OS.execute(command[0], command.slice(1), [], false, false)"):
                continue
            if path == "TerraForest/addons/world_runtime/local_test_client.gd" and "OS.create_process(executable,args)" in line:
                continue
            if path == "TerraForest/addons/structures/render_bake_editor.gd" and (
                    '["--headless",' in line and "--display-driver" not in line):
                continue
            yield number
        elif suffix in (".cmd", ".bat", ".ps1", ".psm1", ".sh", ".bash", ".yml", ".yaml"):
            if "--visible-render" in line or "--attended" in line:
                yield number
                continue
            if "run_godot_check.py" in line and not re.search(r"[;&|]", line):
                continue
            if path == "TerraForest/Worlds.cmd" and '"%~dp0..\\Launcher" -- %*' in line:
                continue
            if path == "TerraForest/launchers/legacy/Play Regional Terrain.cmd" and (
                    "--human-playtest" in line or stripped.lower().startswith(("echo ", "if "))):
                continue
            if re.search(r"(?i)\bgodot(?:_exe|\b(?![-.]default))|terraforest\.exe|--headless|--main-pack", line):
                yield number
        elif re.search(r"\b(?:CreateProcess[AW]?|ShellExecute[AW]?|(?:_w)?popen|system|"
                       r"execv\w*|Process\.Start|child_process\.\w+)\s*\(", line):
            yield number


def audit(staged=False):
    # Read the index for commits, even when the working tree has further edits.
    command = (["diff", "--cached", "--diff-filter=ACMRT", "--name-only"] if staged
               else ["ls-files", "--cached", "--others", "--exclude-standard"])
    # Pass the mapping explicitly. On Windows, test fixtures that restore
    # os.environ can otherwise drop inherited empty Git configuration values.
    environment = dict(os.environ)
    names = subprocess.check_output(["git", *command, "-z"], cwd=ROOT, env=environment)
    suffixes = set(".py .pyw .gd .cmd .bat .ps1 .psm1 .sh .bash .yml .yaml "
                   ".cpp .h .hpp .cc .c .cs .js .mjs .ts".split())
    errors = []
    for path in names.decode("utf-8").split("\0"):
        file = ROOT / path
        if file.suffix.lower() not in suffixes or (not staged and not file.is_file()):
            continue
        data = (subprocess.check_output(["git", "cat-file", "blob", ":" + path], cwd=ROOT, env=environment)
                if staged else file.read_bytes())
        source = data.decode("utf-8-sig", errors="replace")
        errors.extend(f"{path}:{line}" for line in violations(path, source))
    if errors:
        raise AssertionError("Use the protected Godot runner and avoid desktop input injection\n" + "\n".join(errors))


class LaunchPolicyTests(unittest.TestCase):
    def test_detects_bypasses(self):
        for path, snippet in [
            ("x.py", "import subprocess as sp\ncmd=[engine, '--', '--headless']\nsp.run(cmd)"),
            ("x.py", "from subprocess import Popen as spawn\nspawn(['godot','--headless'])"),
            ("x.py", "slot.launch(subprocess.Popen, [args.godot, '--path', root])"),
            ("x.py", "spawn = subprocess.run\nspawn(['TerraForest.exe'])"),
            ("x.py", "subprocess.run(['powershell', '-Command', 'Start-Process godot'])"),
            ("x.py", "execute(command, isolated_render=False)"),
            ("x.py", "args.append('--attended')"),
            ("x.py", "ctypes.windll.user32.SetCursorPos(x, y)"),
            ("x.py", "import pyautogui as ui\nui.moveTo(x, y)"),
            ("x.py", "user32.mouse_event(flags, x, y, 0, 0)"),
            ("x.py", "user32.SetForegroundWindow(hwnd)"),
            ("x.py", "user32.SwitchDesktop(handle)"),
            ("x.py", "user32.GetAsyncKeyState(key)"),
            ("x.py", "import keyboard as keys\nkeys.hook(callback)"),
            ("x.py", "import pyautogui as gui\ngui.hotkey('alt','tab')"),
            ("x.cpp", "RegisterRawInputDevices(devices, count, size);"),
            ("x.ps1", "$shell.AppActivate($pid)"),
            ("x.ps1", "[System.Windows.Forms.Cursor]::Position = $center"),
            ("x.cpp", "SetPhysicalCursorPos(x, y);"),
            ("x.py", "check_args.append('--visible-render')"),
            ("x.gd", "OS.create_process(OS.get_executable_path(), arguments)"),
            ("x.ps1", "Start-Process $env:GODOT_EXE -WindowStyle Hidden"),
            ("x.cmd", '"%GODOT_EXE%" --path .'),
            ("x.cpp", "CreateProcessW(executable, args);"),
        ]:
            with self.subTest(path=path, code=snippet):
                self.assertTrue(list(violations(path, snippet)))

    def test_permits_protected_checks(self):
        for path, snippet in [
            ("x.py", "godot_process.run([engine, '--headless'])"),
            ("x.cmd", "py -3 tools/run_godot_check.py check --headless --require PASS"),
            ("x.gd", 'preload("res://addons/world_runtime/check_process.gd").start(args)'),
            ("x.gd", "cursor.position = get_local_mouse_position()"),
        ]:
            self.assertEqual(list(violations(path, snippet)), [])

    def test_repository(self):
        audit()


if __name__ == "__main__":
    if sys.argv[1:] == ["--staged"]:
        try:
            audit(staged=True)
        except AssertionError as error:
            raise SystemExit(str(error))
    else:
        unittest.main()
