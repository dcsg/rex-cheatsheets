"""Exercise the Lua block with Rex on a private Unix socket, without a desktop client."""

import json
import os
import shutil
import subprocess
import tempfile
import time
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
PROMPTS = (
    "Where should I start reading this project?",
    "Trace one request from input to output.",
    "What evidence would explain this failure?",
    "Which behavior could this patch break?",
    "Which edge case needs a test?",
    "What could we remove without changing the result?",
    "What changed, what passed, and what remains open?",
    "Describe the changes a user would notice.",
)


class RexServer(unittest.TestCase):
    registration = 'require("plugins.cheatsheets")'

    @classmethod
    def setUpClass(cls):
        temp = tempfile.TemporaryDirectory(dir="/tmp")
        cls.addClassCleanup(temp.cleanup)
        home = cls.home = Path(temp.name)
        cls.prompts = home / ".config/rex/cheatsheets/prompts.md"
        cls.env = {"PATH": os.environ["PATH"], "HOME": str(home), "XDG_RUNTIME_DIR": str(home),
                   "SHELL": "/bin/sh", "LANG": "C.UTF-8"}
        config = home / ".config/rex/init.lua"
        plugins = config.parent / "plugins"
        plugins.mkdir(parents=True)
        (plugins / "cheatsheets").symlink_to(ROOT, target_is_directory=True)
        config.write_text(f'{cls.registration}\n'
                          'rex.bind("ctrl+cmd+p", "prompts_cheatsheet")\n')
        socket = home / "rex/server.sock"
        socket.parent.mkdir()
        cls.address = "unix://" + str(socket)
        cls.log = home / "server.log"
        with cls.log.open("w") as log:
            server = subprocess.Popen(
                ["rex", "server", "run", "--listen", cls.address, "--restore=false",
                 "--state-dir", home / "state", "--config", config],
                env=cls.env, stdout=log, stderr=subprocess.STDOUT,
            )
        cls.addClassCleanup(server.wait, 10)
        cls.addClassCleanup(server.terminate)
        for _ in range(100):
            if server.poll() is not None:
                raise RuntimeError(cls.log.read_text())
            if socket.exists():
                break
            time.sleep(.05)
        else:
            raise TimeoutError("Test server did not start")

    def rex(self, *args):
        return subprocess.check_output(
            ["rex", "--server", self.address, "--autostart=false", *args],
            env=self.env, text=True, timeout=6,
        )

    def setUp(self):
        session = json.loads(self.rex("new", "Test", "--shell=none", "--json", "--", shutil.which("cat")))
        self.session = session["session_id"]
        self.addCleanup(self.rex, "kill", self.session)
        self.base = session["initial_windows"][0]["block_ids"][0]
        self.prompts.unlink(missing_ok=True)

    def tearDown(self):
        self.assertNotRegex(self.log.read_text(), r"level=(WARN|ERROR)|plugin failed to start")

    def open(self, action="prompts_cheatsheet", *args):
        result = json.loads(self.rex("do", "-b", self.base, action, *args, "--json"))
        self.picker = result["block_ids"][0]
        self.size(100, 26)
        window = self.window()
        self.assertEqual(len(window["layers"]), 2)
        self.assertEqual(window["layers"][1]["kind"], "floating")
        self.assertEqual(window["layers"][1]["blocks"][0]["flavor"], "rex.cheatsheets.browser")
        self.assertEqual(window["focused_block_id"], self.picker)

    def window(self):
        return json.loads(self.rex("session", "inspect", self.session, "--json"))["windows"][0]

    def size(self, columns, rows):
        self.rex("block", "call", "-b", self.picker, "resize", json.dumps({"columns": columns, "rows": rows}))

    def keys(self, *keys):
        for key in keys:
            self.rex("send-key", "--action", "press", "-b", self.picker, key)

    def close_picker(self):
        self.rex("send-key", "--action", "press", "-b", self.picker, "escape")
        for _ in range(60):
            view = self.window()
            if len(view["layers"]) == 1 and view["focused_block_id"] == self.base:
                return
            time.sleep(.03)
        self.fail("Esc did not return focus to the original pane")

    def insert(self, text):
        self.rex("block", "call", "-b", self.picker, "input", json.dumps({"parts": [{"paste": text}]}))

    def screen(self, expected, target=None):
        for _ in range(60):
            text = self.rex("capture", "-b", target or self.picker, "--trim")
            if expected in text:
                return text
            time.sleep(.03)
        self.fail(f"Missing {expected!r} in\n{text}")


class Browser(RexServer):
    def add_docs(self):
        docs = self.prompts.parent / "docs"
        docs.mkdir(parents=True)
        self.addCleanup(shutil.rmtree, docs)
        (docs / "handoff.md").write_text("# Handoff\n\nCheck the build.\n" + "Next step\n" * 40)
        (docs / "release.md").write_text("# Release\n\nReview changes.")

    def test_docs_appear_only_with_markdown(self):
        self.open()
        screen = self.screen("2 Skills")
        self.assertIn("1 Prompts", screen)
        self.assertNotIn("Docs", screen)
        self.close_picker()
        docs = self.prompts.parent / "docs"
        docs.mkdir()
        self.addCleanup(shutil.rmtree, docs)
        (docs / "skip.txt").write_text("Plain text")
        self.open()
        self.assertNotIn("Docs", self.screen("2 Skills"))
        self.close_picker()
        note = docs / "notes.md"
        note.write_text("Personal notes")
        self.open()
        self.assertIn("2 Docs", self.screen("3 Skills"))
        self.keys("tab", "enter")
        self.screen("Personal notes")
        self.keys("escape")
        self.screen("notes.md")
        self.close_picker()
        note.unlink()
        self.open()
        self.assertNotIn("Docs", self.screen("2 Skills"))

    def test_floating_shortcut(self):
        bindings = json.loads(self.rex("keymap", "--json"))["bindings"]
        action = next(b["action"] for b in bindings if b["keys"] == ["ctrl+cmd+p"])
        self.assertEqual(action, "prompts_cheatsheet")
        self.open(action)
        self.screen("1 Prompts")
        self.rex("do", "-b", self.picker, action)
        self.assertEqual(self.window()["focused_block_id"], self.base)

    def test_shortcuts_preserve_draft(self):
        self.open()
        self.keys("n", "enter")
        self.insert("Keep me")
        self.keys("enter", "enter")
        self.insert("one\ntwo")
        self.screen("two")
        for action in ("prompts_cheatsheet", "skills_cheatsheet", "prompt_guide"):
            self.rex("do", "-b", self.picker, action)
            self.assertEqual(self.window()["focused_block_id"], self.picker)
            self.screen("Keep me")
        self.keys("ctrl+d")
        self.screen("Saved")
        self.assertIn("## Keep me\n\none\ntwo", self.prompts.read_text())
        self.keys("e", "escape")
        self.screen("Esc again")
        self.keys("escape")
        self.screen("Enter paste")

    def test_groups_and_navigation(self):
        self.open()
        self.keys("j", "j", "j", "j")
        screen = self.screen("5/8")
        left = [line.split("│")[0].strip() for line in screen.splitlines()[2:-2]]
        expected = ["Understand", "Map the code", "Explain a failure", "Review",
                    "Check the change", "Simplify the code", "Share", "Draft release notes"]
        for label in expected:
            self.assertIn(label, left)
        positions = [left.index(label) for label in expected]
        self.assertEqual(positions, sorted(positions))
        self.assertNotIn("g guide", screen)
        self.rex("send", "-b", self.picker, "\x1b[<0;4;3M\x1b[<0;4;3m")
        self.keys("j")
        self.screen("6/8")
        self.rex("send", "-b", self.picker, "\x1b[<0;4;6M\x1b[<0;4;6m")
        self.screen("What evidence would")
        self.keys("g")
        self.screen("Where should I start")
        self.keys("shift+g")
        self.screen("8/8")
        self.size(92, 10)
        self.keys("g", "j", "j", "j")
        self.assertIn("Review", self.screen("4/8"))
        self.keys("k")
        self.assertIn("Understand", self.screen("3/8"))

    def test_commands_and_focus(self):
        self.add_docs()
        self.open()
        self.assertIn("2 Docs", self.screen("1 Prompts"))
        self.assertEqual(self.prompts.read_bytes(), (ROOT / "defaults/prompts.md").read_bytes())
        self.assertEqual(self.prompts.stat().st_mode & 0o077, 0)
        for i, prompt in enumerate(PROMPTS):
            if i:
                self.keys("j")
            screen = self.screen(f"{i+1}/8")
            self.assertIn(prompt, screen)
            self.assertIn("Result", screen)
            self.assertNotIn(" | ", screen)
        self.keys("home", "j")
        before = self.screen("Trace one request")
        self.keys("tab", "enter")
        self.screen("Check the build.")
        self.assertEqual(self.window()["focused_block_id"], self.picker)
        self.keys("shift+g")
        self.screen("100% read")
        self.keys("escape", "shift+tab")
        self.assertEqual(before, self.screen("Trace one request"))
        self.keys("enter")
        self.assertEqual(self.screen("request", self.base).strip(), PROMPTS[1])
        self.assertEqual(self.window()["focused_block_id"], self.base)

    def test_tabs_search_and_mouse(self):
        self.add_docs()
        self.open()
        self.keys("j", "tab")
        self.screen("handoff.md")
        self.keys("enter")
        self.screen("Check the build.")
        self.keys("escape", "j", "enter")
        self.screen("Review changes.")
        self.keys("escape", "tab", "j")
        self.screen("Reduce a failure")
        self.keys("tab")
        self.screen("Trace one request")
        self.keys("/")
        self.insert("Trace one")
        self.keys("enter")
        self.screen("/Trace one")
        self.keys("escape")
        self.screen("1/8")
        self.rex("send", "-b", self.picker, "\x1b[<65;10;5M")
        self.screen("2/8")
        self.rex("send", "-b", self.picker, "\x1b[<0;15;1M\x1b[<0;15;1m")
        self.screen("handoff.md")
        self.keys("shift+tab")
        self.screen("Trace one request")

    def test_narrow(self):
        self.add_docs()
        self.open()
        self.size(20, 8)
        self.assertIn("Tab", self.screen("1/8"))
        self.keys("j")
        self.screen("Trace one")
        self.keys("space")
        self.screen("2/8")
        self.keys("b")
        self.screen("Trace one")
        self.keys("tab", "enter")
        self.screen("Handoff")
        self.keys("d")
        self.screen("Esc back")
        self.size(100, 24)
        self.keys("g")
        self.screen("Check the build.")
        self.keys("escape", "shift+tab")
        self.screen("Trace one request")

    def test_edit_and_safe_paste(self):
        self.open()
        initial = self.prompts.read_bytes()
        self.keys("n", "enter")
        self.insert("New item")
        self.keys("enter", "enter")
        self.insert("first\nsecond")
        self.keys("ctrl+d")
        self.screen("Saved")
        self.assertIn("first\nsecond", self.prompts.read_text())
        self.keys("enter")
        self.screen("would run each line")
        self.assertFalse(self.rex("capture", "-b", self.base, "--trim").strip())
        self.keys("c")
        self.screen("Copied")
        self.keys("e", "down", "down")
        self.insert("!")
        self.keys("ctrl+d")
        self.screen("Saved")
        self.assertIn("first!\nsecond", self.prompts.read_text())
        self.keys("d", "escape")
        self.assertIn("New item", self.prompts.read_text())
        self.keys("d", "y")
        self.screen("Deleted")
        self.assertEqual(initial, self.prompts.read_bytes())

    def test_midline_paste(self):
        self.open()
        self.keys("n", "enter")
        self.insert("Insert lines")
        self.keys("enter", "enter")
        self.insert("α界x")
        self.keys("left", "left")
        self.insert("a\nb\nc")
        self.keys("enter", "ctrl+d")
        self.screen("Saved")
        self.assertIn("αa\nb\nc\n界x", self.prompts.read_text())

    def test_save_preserves_prompt_symlink(self):
        target = self.home / "original.md"
        original = "# Local\n## Example\nOriginal text\n"
        target.write_text(original)
        self.prompts.parent.mkdir(parents=True, exist_ok=True)
        self.prompts.symlink_to(target)
        self.open()
        self.screen("Original text")
        self.keys("e", "down", "down")
        self.insert(" changed")
        self.keys("ctrl+d")
        self.screen("Edit the source of the symlink instead")
        self.assertTrue(self.prompts.is_symlink())
        self.assertEqual(self.prompts.resolve(), target.resolve())
        self.assertEqual(target.read_text(), original)

    def test_conflict(self):
        self.open()
        self.keys("e")
        self.screen("Ctrl+D save")
        self.prompts.write_text("external edit")
        self.keys("ctrl+d")
        self.screen("File changed")
        self.keys("ctrl+y")
        self.screen("Draft copied")
        self.assertEqual(self.prompts.read_text(), "external edit")

    def test_markdown_sources(self):
        folder = self.prompts.parent / "docs"
        folder.mkdir(parents=True, exist_ok=True)
        self.addCleanup(shutil.rmtree, folder)
        (folder / "quick.md").write_text("# Quick\n\033[31mred\033[0m\n")
        (folder / "large.md").write_text("a"*65537)
        (folder / ".ignore.md").write_text("private")
        (folder / ".ignore").mkdir()
        (folder / ".ignore/internal.md").write_text("private")
        (folder / "ignore.txt").write_text("private")
        (folder / "ignore.md").symlink_to(folder / "ignore.txt")
        self.open("prompt_guide")
        screen = self.screen("quick.md")
        self.assertNotIn("ignore", screen)
        self.assertNotIn("internal.md", screen)
        self.keys("enter")
        self.screen("exceeds")
        self.keys("j", "enter")
        self.screen("red")
        self.keys("escape")
        self.screen("quick.md")
        self.close_picker()
        (folder / "team").mkdir()
        (folder / "team/quick.md").write_text("Nested example")
        self.open("prompt_guide", "topic=quick")
        self.screen("red")
        self.close_picker()
        self.open("prompt_guide", "topic=team/quick")
        self.screen("Nested example")
        self.close_picker()
        self.open("prompt_guide", "topic=../init")
        self.screen("Document unavailable")

    def test_shared_guides_stay_out_of_picker(self):
        shared = self.home / ".config/rex/guides"
        shared.mkdir()
        self.addCleanup(shutil.rmtree, shared)
        (shared / "private.md").write_text("Another plugin's guide")
        self.open("prompt_guide", "topic=private")
        self.screen("Document unavailable")

    def test_skills_override(self):
        skills = self.home / ".config/rex/cheatsheets/skills.txt"
        skills.parent.mkdir(parents=True, exist_ok=True)
        skills.write_text("@ Local\n# Tools\nAsk|When stuck|Try a smaller step.\n")
        self.addCleanup(skills.unlink)
        self.open("skills_cheatsheet")
        self.assertNotIn("Development", self.screen("Try a smaller step."))

    def test_empty_prompts(self):
        self.prompts.parent.mkdir(parents=True, exist_ok=True)
        self.prompts.write_text("# Empty\n")
        self.open()
        self.assertNotIn("Prompts", self.screen("1 Skills"))
        self.keys("n", "enter", "x", "enter", "enter", "y", "ctrl+d")
        self.screen("1 Prompts")
        self.assertIn("## x", self.prompts.read_text())


class CommandGroups(RexServer):
    registration = """assert(loadfile(os.getenv("HOME") .. "/.config/rex/plugins/cheatsheets/init.lua"))({
        tabs={{name="Shortcuts",type="prompts",source="~/commands.md",
        prefix="/review",groups={{name="Checks",commands={"check"},children=true}}}}})"""

    def test_command_children(self):
        (self.home / "commands.md").write_text(
            "# Quality\n## Start\n/review check\n## Lint\n/review check lint\n"
            "## Tests\n/review check tests\n## Notes\nWrite notes.\n"
        )
        self.open()
        screen = self.screen("1/4")
        for label in ("Checks", "├ Lint", "└ Tests", "Other prompts"):
            self.assertIn(label, screen)
        self.keys("j", "j")
        self.screen("/review check tests")


class CustomTabs(RexServer):
    registration = """require("plugins.cheatsheets").setup{tabs={
      {name="Runbooks",type="markdown",source="~/docs"},
      {name="Missing",type="markdown",source="~/missing"},
      {name="Shortcuts",type="prompts",source="~/my.md"},
    }}"""

    def test_user_defined(self):
        docs = self.home / "docs/ops"
        docs.mkdir(parents=True)
        (docs / "release.md").write_text("# Release instructions\nUse the checklist.")
        (self.home / "my.md").write_text("# Local\n## Release\n/deploy now\n")
        self.open()
        screen = self.screen("/deploy now")
        self.assertIn("1 Runbooks", screen)
        self.assertIn("2 Shortcuts", screen)
        self.assertNotIn("Missing", screen)
        self.keys("shift+tab")
        self.screen("ops/release.md")
        self.keys("enter")
        self.screen("Use the checklist.")
        self.keys("escape", "tab", "enter")
        self.assertEqual(self.screen("deploy", self.base).strip(), "/deploy now")
