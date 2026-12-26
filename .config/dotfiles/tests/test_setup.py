import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest


ROOT = Path(__file__).resolve().parents[3]
REAL_GIT = shutil.which("git")
PWSH = os.environ.get("DOTFILES_TEST_PWSH") or shutil.which("pwsh")


class SetupContract:
    engine = "bash"

    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(prefix="dotfiles-test-")
        self.addCleanup(self.temp.cleanup)
        self.base = Path(self.temp.name)
        self.repo = self.base / "dotfiles"
        self.target = self.base / "target with spaces"
        self.bin = self.base / "bin"
        self.state = self.base / "state"
        for path in (self.repo, self.target, self.bin, self.state):
            path.mkdir()
        for relative in ("install.sh", "install.ps1", ".config/agents/AGENTS.md"):
            dest = self.repo / relative
            dest.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(ROOT / relative, dest)
        self.config = self.repo / ".config/dotfiles"
        shutil.copytree(ROOT / ".config/dotfiles", self.config)
        self.upstream = self.base / "upstream"
        skill = self.upstream / "skills/example"
        (skill / "references").mkdir(parents=True)
        (skill / "SKILL.md").write_text("---\nname: example\ndescription: Fixture\n---\n")
        (skill / "references/details.md").write_text("Complete supporting material.\n")
        self.git("init", "--quiet", str(self.upstream))
        self.git("-C", str(self.upstream), "add", ".")
        self.git("-C", str(self.upstream), "-c", "user.name=Fixture", "-c",
                 "user.email=fixture@example.invalid", "commit", "--quiet", "-m", "Fixture")
        self.pin = self.git("-C", str(self.upstream), "rev-parse", "HEAD").strip()
        (self.config / "skills.tsv").write_text(
            f"{self.upstream}\t{self.pin}\tskills/example\texample\n")
        self.env = dict(os.environ, PATH=str(self.bin) + os.pathsep + os.environ["PATH"],
                        DOTFILES_TARGET_HOME=str(self.target), DOTFILES_FIXTURE_STATE=str(self.state),
                        OS="Windows_NT", GIT_CONFIG_GLOBAL=str(self.base / "empty-gitconfig"),
                        XDG_CONFIG_HOME=str(self.base / "runtime-config"),
                        XDG_DATA_HOME=str(self.base / "runtime-data"),
                        XDG_CACHE_HOME=str(self.base / "runtime-cache"))
        self.env.pop("CODEX_HOME", None)
        self.env.pop("CLAUDE_CONFIG_DIR", None)
        self.write_executable("uname", '#!/bin/sh\nprintf "Darwin\\n"\n')
        for tool in ("gh", "rg", "jq", "codex", "claude"):
            self.write_executable(tool, f'''#!/bin/sh
test ! -f "$DOTFILES_FIXTURE_STATE/missing-{tool}"
''')
        self.write_executable("git", f'#!/bin/sh\nexec "{REAL_GIT}" "$@"\n')
        self.write_executable("brew", '''#!/bin/sh
printf '%s\\n' "$*" >> "$DOTFILES_FIXTURE_STATE/package-calls"
test ! -f "$DOTFILES_FIXTURE_STATE/install-failure" || exit 9
for arg; do package=$arg; done
case "$package" in ripgrep) tool=rg;; claude-code) tool=claude;; *) tool=$package;; esac
rm -f "$DOTFILES_FIXTURE_STATE/missing-$tool"
''')
        self.write_executable("winget", '''#!/bin/sh
printf '%s\\n' "$*" >> "$DOTFILES_FIXTURE_STATE/package-calls"
test ! -f "$DOTFILES_FIXTURE_STATE/install-failure" || exit 9
for arg; do
  if [ "$previous" = --id ]; then package=$arg; fi
  previous=$arg
done
case "$package" in
  GitHub.cli) tool=gh;; BurntSushi.ripgrep.MSVC) tool=rg;;
  jqlang.jq) tool=jq;; Anthropic.ClaudeCode) tool=claude;; Git.Git) tool=git;;
  *) exit 8;;
esac
rm -f "$DOTFILES_FIXTURE_STATE/missing-$tool"
''')

    def git(self, *args):
        return subprocess.check_output([REAL_GIT, *args], text=True, stderr=subprocess.PIPE)

    def write_executable(self, name, text):
        path = self.bin / name
        path.write_text(text)
        path.chmod(0o755)

    def run_setup(self, *extra):
        if self.engine == "bash":
            command = ["/bin/bash", str(self.repo / "install.sh")]
        else:
            entry = getattr(self, "powershell_entry", self.repo / "install.ps1")
            command = [PWSH, "-NoProfile", "-File", str(entry)]
        return subprocess.run([*command, *extra], env=self.env, capture_output=True, text=True)

    def assert_success(self, result):
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)

    def snapshot(self):
        return {str(p.relative_to(self.target)): (p.read_bytes(), p.stat().st_mtime_ns)
                for p in self.target.rglob("*") if p.is_file()}

    def test_apply_restores_complete_skills_and_is_repeatable(self):
        first = self.run_setup()
        self.assert_success(first)
        for agent in (".agents", ".claude"):
            self.assertEqual((self.target / agent / "skills/example/references/details.md").read_text(),
                             "Complete supporting material.\n")
        before = self.snapshot()
        self.assert_success(self.run_setup())
        self.assertEqual(self.snapshot(), before)
        self.assertFalse((self.state / "package-calls").exists())
        rules = (self.target / ".codex/AGENTS.md").read_text()
        if self.engine == "powershell":
            self.assertNotIn("The shell is zsh", rules)
            self.assertIn("# Windows environment", rules)
        else:
            self.assertIn("The shell is zsh", rules)

    def test_conflicting_configuration_is_backed_up_once(self):
        target = self.target / ".claude/CLAUDE.md"
        target.parent.mkdir()
        target.write_text("Keep these local instructions.\n")
        self.assert_success(self.run_setup())
        self.assertNotEqual(target.read_text(), "Keep these local instructions.\n")
        backup_root = self.target / ".local/share/dotfiles/backups"
        backups = list(backup_root.glob("*/CLAUDE.md"))
        self.assertEqual(len(backups), 1)
        self.assertEqual(backups[0].read_text(), "Keep these local instructions.\n")
        self.assert_success(self.run_setup())
        self.assertEqual(list(backup_root.glob("*/CLAUDE.md")), backups)

    def test_install_missing_package_once(self):
        (self.state / "missing-gh").touch()
        self.assert_success(self.run_setup())
        calls = (self.state / "package-calls").read_text()
        if self.engine == "powershell":
            self.assertIn("--id GitHub.cli --exact --source winget", calls)
        else:
            self.assertIn("--formula gh", calls)
        self.assert_success(self.run_setup())
        self.assertEqual((self.state / "package-calls").read_text(), calls)

    def test_package_failure_is_not_hidden(self):
        (self.state / "missing-gh").touch()
        (self.state / "install-failure").touch()
        result = self.run_setup()
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("FAIL", result.stdout + result.stderr)

    def test_changed_snapshot_is_rejected(self):
        self.assert_success(self.run_setup())
        snapshot = self.target / ".local/share/dotfiles/sources" / self.pin
        (snapshot / "skills/example/SKILL.md").write_text("Changed upstream snapshot.\n")
        result = self.run_setup()
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("Changed skill snapshot", result.stdout + result.stderr)
        self.assertNotEqual((self.target / ".agents/skills/example/SKILL.md").read_text(),
                            "Changed upstream snapshot.\n")

    def test_missing_skill_file_is_restored(self):
        self.assert_success(self.run_setup())
        reference = self.target / ".agents/skills/example/references/details.md"
        reference.unlink()
        self.assert_success(self.run_setup())
        self.assertEqual(reference.read_text(), "Complete supporting material.\n")

    def test_invalid_options_make_no_changes(self):
        self.assertNotEqual(self.run_setup("--unknown").returncode, 0)
        self.assertEqual(list(self.target.iterdir()), [])

    def test_custom_agent_directories(self):
        self.env["CODEX_HOME"] = str(self.target / "custom-codex")
        self.env["CLAUDE_CONFIG_DIR"] = str(self.target / "custom-claude")
        self.assert_success(self.run_setup())
        self.assertTrue((self.target / "custom-codex/AGENTS.md").is_file())
        self.assertTrue((self.target / "custom-claude/CLAUDE.md").is_file())
        self.assertTrue((self.target / "custom-claude/skills/example/references/details.md").is_file())
        self.assertFalse((self.target / ".claude").exists())
        self.assertFalse((self.target / ".codex").exists())

    def test_failed_fetch_returns_failure(self):
        (self.config / "skills.tsv").write_text(
            f"{self.base / 'missing-repository'}\t{self.pin}\tskills/example\texample\n")
        result = self.run_setup()
        self.assertNotEqual(result.returncode, 0)
        self.assertFalse((self.target / ".agents/skills/example").exists())


class BashSetup(SetupContract, unittest.TestCase):
    pass


@unittest.skipUnless(PWSH, "Set DOTFILES_TEST_PWSH to a PowerShell executable.")
class PowerShellSetup(SetupContract, unittest.TestCase):
    engine = "powershell"

    def prepare_native_fixture(self):
        self.powershell_entry = self.repo / "native-fixture.ps1"
        self.powershell_entry.write_text('''function Invoke-WebRequest {
    param($Uri, $OutFile, [switch]$UseBasicParsing)
    if ($Uri -ne 'https://chatgpt.com/codex/install.ps1') { throw 'Unexpected installer URL.' }
    [IO.File]::WriteAllText($OutFile, '# Native installer fixture')
}
& "$PSScriptRoot/install.ps1"
exit $LASTEXITCODE
''')
        self.write_executable("powershell.exe", '''#!/bin/sh
printf '%s\\n' "$*" >> "$DOTFILES_FIXTURE_STATE/native-calls"
test ! -f "$DOTFILES_FIXTURE_STATE/install-failure" || exit 9
rm -f "$DOTFILES_FIXTURE_STATE/missing-codex"
''')
        (self.state / "missing-codex").touch()

    def test_native_codex_install_uses_downloaded_script(self):
        self.prepare_native_fixture()
        self.assert_success(self.run_setup())
        calls = (self.state / "native-calls").read_text()
        self.assertIn("-NoProfile -File", calls)
        self.assert_success(self.run_setup())
        self.assertEqual((self.state / "native-calls").read_text(), calls)

    def test_native_installer_failure_is_reported(self):
        self.prepare_native_fixture()
        (self.state / "install-failure").touch()
        self.assertNotEqual(self.run_setup().returncode, 0)


if __name__ == "__main__":
    unittest.main()
