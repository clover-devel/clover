"""Unit tests for clover-core, libclover.sh, the clover CLI and session mode."""

import json
import os
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

# Keep the repository clean: never write __pycache__ under packaging/.
sys.dont_write_bytecode = True

REPO_ROOT = Path(__file__).resolve().parents[1]
CORE_LIB = REPO_ROOT / "packaging" / "clover-core" / "usr" / "lib" / "clover"
CLOVER_BIN = REPO_ROOT / "packaging" / "clover-core" / "usr" / "local" / "bin" / "clover"
LIB_SH = CORE_LIB / "libclover.sh"
SESSION_HELPER = (REPO_ROOT / "packaging" / "clover-base-config" / "usr" / "lib"
                  / "clover" / "clover-session-mode")

if str(CORE_LIB) not in sys.path:
    sys.path.insert(0, str(CORE_LIB))

from clover_core import actions, bridge, edition  # noqa: E402
from clover_core.errors import ExitCode  # noqa: E402


def base_action(**overrides):
    action = {
        "id": "demo-tool",
        "title": "Demo",
        "desc": "Demo action",
        "cat": "tools",
        "icon": "system-run",
        "pkgs": [],
        "cmd": "echo demo",
    }
    action.update(overrides)
    return action


class ActionSchemaTests(unittest.TestCase):
    def test_valid_pack(self):
        self.assertEqual(actions.validate_action_pack([base_action()]), [])

    def test_valid_object_pack(self):
        pack = {"schema": 1, "actions": [base_action()]}
        self.assertEqual(actions.validate_action_pack(pack), [])

    def test_unsupported_schema(self):
        errors = actions.validate_action_pack({"schema": 2, "actions": []})
        self.assertTrue(errors)

    def test_missing_required_fields(self):
        errors = actions.validate_action_pack([{"id": "x1", "cat": "tools", "cmd": "true"}])
        joined = "\n".join(errors)
        self.assertIn("title", joined)
        self.assertIn("desc", joined)

    def test_bad_id_and_category(self):
        errors = actions.validate_action_pack(
            [base_action(id="Bad ID", cat="nope")]
        )
        joined = "\n".join(errors)
        self.assertIn("id", joined)
        self.assertIn("category", joined)

    def test_unknown_field(self):
        errors = actions.validate_action_pack([base_action(bogus=1)])
        self.assertTrue(any("unknown field" in e for e in errors))

    def test_duplicate_ids(self):
        errors = actions.validate_action_pack([base_action(), base_action()])
        self.assertTrue(any("duplicate" in e for e in errors))

    def test_needs_runner(self):
        errors = actions.validate_action_pack([{"id": "norunner", "title": "T", "desc": "D"}])
        self.assertTrue(any("tool, cmd, page, internal" in e for e in errors))

    def test_repository_pack_is_valid(self):
        pack = (REPO_ROOT / "packaging" / "clover-magic" / "usr" / "share"
                / "clover" / "central" / "actions.d" / "50-clover-modern.json")
        report = actions.validate_action_file(pack)
        self.assertTrue(report["ok"], report["errors"])
        self.assertEqual(report["actions"], 3)

    def test_schema_document_matches_validator(self):
        schema = actions.schema_document()
        props = set(schema["$defs"]["action"]["properties"])
        self.assertEqual(props, actions.ALLOWED_FIELDS)
        self.assertTrue(set(actions.REQUIRED_FIELDS).issubset(props))
        self.assertIsInstance(actions.schema_path(), Path)


class EditionTests(unittest.TestCase):
    def test_detect_profile_from_env(self):
        self.assertEqual(edition.detect_profile({}, {"CLOVER_EDITION": "desktop"}), "desktop")
        self.assertEqual(edition.detect_profile({}, {"CLOVER_EDITION": "server"}), "server")
        self.assertEqual(edition.detect_profile({}, {"CLOVER_EDITION": "summit-trinity"}), "summit")
        self.assertEqual(edition.detect_profile({}, {"CLOVER_EDITION": "openbox"}), "openbox")
        self.assertEqual(edition.detect_profile({}, {"CLOVER_EDITION": "netinstall"}), "netinstall")

    def test_detect_profile_from_release_data(self):
        data = {"CLOVER_EDITION": "summit", "NAME": "Clover Summit"}
        self.assertEqual(edition.detect_profile(data, {}), "summit")

    def test_detect_init(self):
        self.assertEqual(edition.detect_init("init", ""), "sysvinit")
        self.assertEqual(edition.detect_init("runit-init", ""), "runit")
        self.assertEqual(edition.detect_init("init", "BOOT_IMAGE=x init=/sbin/runit-init"), "runit")
        self.assertEqual(edition.detect_init("weird", ""), "unknown")

    def test_fun_policy(self):
        self.assertTrue(edition.fun_allowed("desktop", is_tty=True))
        self.assertTrue(edition.fun_allowed("desktop", fun_flag=True, is_tty=True))
        self.assertFalse(edition.fun_allowed("desktop", is_tty=False))
        self.assertFalse(edition.fun_allowed("desktop", fun_flag=True, is_tty=False))
        self.assertFalse(edition.fun_allowed("desktop", json_mode=True, fun_flag=True))
        self.assertFalse(edition.fun_allowed("desktop", quiet=True, fun_flag=True))
        self.assertFalse(edition.fun_allowed("desktop", is_tty=True, no_fun=True))
        self.assertFalse(edition.fun_allowed("summit", fun_flag=True, is_tty=True))
        self.assertFalse(edition.fun_allowed("server", fun_flag=True, is_tty=True))


class CliTests(unittest.TestCase):
    def run_cli(self, *args, extra_env=None):
        env = dict(os.environ)
        env.update({
            "CLOVER_PROFILE": "desktop",
            "CLOVER_EDITION": "desktop",
            "CLOVER_LANG": "en",
            "CLOVER_LOG_DIR": self.tmp,
            "PYTHONDONTWRITEBYTECODE": "1",
        })
        if extra_env:
            env.update(extra_env)
        return subprocess.run(
            [sys.executable, str(CLOVER_BIN)] + list(args),
            capture_output=True, text=True, env=env, check=False,
        )

    def setUp(self):
        self._tmp = tempfile.TemporaryDirectory()
        self.tmp = self._tmp.name

    def tearDown(self):
        self._tmp.cleanup()

    def test_version_json(self):
        proc = self.run_cli("version", "--json")
        self.assertEqual(proc.returncode, 0, proc.stderr)
        data = json.loads(proc.stdout)
        self.assertEqual(data["version"], "27.01.9~alfa")
        self.assertEqual(data["schema"], 1)

    def test_status_json_desktop(self):
        proc = self.run_cli("status", "--json")
        self.assertEqual(proc.returncode, 0, proc.stderr)
        data = json.loads(proc.stdout)
        self.assertEqual(data["profile"], "desktop")
        self.assertFalse(data["sober"])
        self.assertIn(data["init"], ("sysvinit", "runit", "unknown"))
        self.assertEqual(data["systemd"], "not used")

    def test_status_fun_sober_in_summit(self):
        proc = self.run_cli("status", "--fun", extra_env={
            "CLOVER_PROFILE": "summit", "CLOVER_EDITION": "summit",
            "CLOVER_FORCE_FUN": "1",
        })
        self.assertEqual(proc.returncode, 0, proc.stderr)
        logo = (REPO_ROOT / "clover-logo.txt").read_text(encoding="utf-8").strip().splitlines()[0]
        self.assertNotIn(logo, proc.stdout)

    def test_status_fun_banner_on_desktop(self):
        proc = self.run_cli("status", "--fun", extra_env={"CLOVER_FORCE_FUN": "1"})
        self.assertEqual(proc.returncode, 0, proc.stderr)
        logo = (REPO_ROOT / "clover-logo.txt").read_text(encoding="utf-8").strip().splitlines()[0]
        self.assertIn(logo, proc.stdout)

    def test_unknown_command_usage(self):
        proc = self.run_cli("definitely-not-a-command")
        self.assertEqual(proc.returncode, int(ExitCode.USAGE))

    def test_actions_validate_good_and_bad(self):
        good = Path(self.tmp) / "good.json"
        good.write_text(json.dumps([base_action()]), encoding="utf-8")
        proc = self.run_cli("actions", "validate", str(good), "--json")
        self.assertEqual(proc.returncode, 0, proc.stdout)
        self.assertTrue(json.loads(proc.stdout)["ok"])

        bad = Path(self.tmp) / "bad.json"
        bad.write_text(json.dumps([{"id": "broken"}]), encoding="utf-8")
        proc = self.run_cli("actions", "validate", str(bad), "--json")
        self.assertEqual(proc.returncode, int(ExitCode.FAIL))
        data = json.loads(proc.stdout)
        self.assertFalse(data["ok"])
        self.assertTrue(data["reports"][0]["errors"])

    def test_repo_action_packs_valid(self):
        proc = self.run_cli("actions", "validate", "--json")
        self.assertEqual(proc.returncode, 0, proc.stderr)
        self.assertTrue(json.loads(proc.stdout)["ok"])

    def test_legacy_dispatch_json_envelope(self):
        fake_dir = Path(self.tmp) / "bin"
        fake_dir.mkdir()
        tool = fake_dir / "clover-init"
        tool.write_text(
            "#!/bin/sh\n"
            "for a in \"$@\"; do printf '%s ' \"$a\"; done\n"
            "printf '\\n'\n",
            encoding="utf-8",
        )
        tool.chmod(0o755)
        proc = self.run_cli("init", "status", "--dry-run", "--json",
                            extra_env={"CLOVER_TOOL_PATH": str(fake_dir)})
        self.assertEqual(proc.returncode, 0, proc.stderr)
        data = json.loads(proc.stdout)
        self.assertTrue(data["ok"])
        self.assertEqual(data["tool"], "clover-init")
        self.assertTrue(data["dry_run"])
        self.assertIn("--dry-run", data["command"])

    def test_log_written(self):
        self.run_cli("version")
        log_file = Path(self.tmp) / "clover.log"
        self.assertTrue(log_file.is_file())
        line = json.loads(log_file.read_text(encoding="utf-8").splitlines()[-1])
        self.assertEqual(line["tool"], "clover")
        self.assertIn("level", line)


class SessionTests(unittest.TestCase):
    def setUp(self):
        self._tmp = tempfile.TemporaryDirectory()
        self.root = Path(self._tmp.name)
        self.sessions = self.root / "usr" / "share" / "wayland-sessions"
        self.sessions.mkdir(parents=True)
        (self.sessions / "plasma.desktop").write_text("[Desktop Entry]\n", encoding="utf-8")
        conf = self.root / "etc" / "sddm.conf.d"
        conf.mkdir(parents=True)
        (conf / "10-clover.conf").write_text("Session=plasmax11.desktop\n", encoding="utf-8")
        self.helper = SESSION_HELPER

    def tearDown(self):
        self._tmp.cleanup()

    def run_helper(self, *args):
        env = dict(os.environ)
        env["CLOVER_ROOT"] = str(self.root)
        return subprocess.run(
            ["bash", str(self.helper)] + list(args),
            capture_output=True, text=True, env=env, check=False,
        )

    def test_x11_wayland_roundtrip(self):
        proc = self.run_helper("x11", "--json")
        self.assertEqual(proc.returncode, 0, proc.stderr)
        data = json.loads(proc.stdout)
        self.assertTrue(data["ok"])
        self.assertEqual(data["mode"], "x11")
        self.assertTrue((self.sessions / "plasma.desktop.clover-disabled").exists())
        self.assertEqual((self.root / "etc" / "clover" / "session-mode").read_text().strip(), "x11")
        conf = (self.root / "etc" / "sddm.conf.d" / "10-clover.conf").read_text()
        self.assertIn("Session=plasmax11.desktop", conf)

        proc = self.run_helper("wayland", "--json")
        self.assertEqual(proc.returncode, 0, proc.stderr)
        data = json.loads(proc.stdout)
        self.assertEqual(data["mode"], "wayland")
        self.assertTrue((self.sessions / "plasma.desktop").exists())
        conf = (self.root / "etc" / "sddm.conf.d" / "10-clover.conf").read_text()
        self.assertIn("Session=plasma.desktop", conf)

    def test_dry_run_changes_nothing(self):
        proc = self.run_helper("x11", "--dry-run", "--json")
        self.assertEqual(proc.returncode, 0, proc.stderr)
        data = json.loads(proc.stdout)
        self.assertTrue(data["dry_run"])
        self.assertIn("hide", data["actions"])
        self.assertTrue((self.sessions / "plasma.desktop").exists())
        self.assertFalse((self.sessions / "plasma.desktop.clover-disabled").exists())

    def test_cli_session_status_via_helper(self):
        env = dict(os.environ)
        env["CLOVER_SESSION_HELPER"] = str(self.helper)
        env["CLOVER_ROOT"] = str(self.root)
        env["CLOVER_LOG_DIR"] = str(self.root / "log")
        proc = subprocess.run(
            [sys.executable, str(CLOVER_BIN), "session", "status", "--json"],
            capture_output=True, text=True, env=env, check=False,
        )
        self.assertEqual(proc.returncode, 0, proc.stderr)
        data = json.loads(proc.stdout)
        self.assertTrue(data["ok"])
        self.assertEqual(data["data"]["wayland_sessions"], "enabled")


class BridgeTests(unittest.TestCase):
    def test_build_command_root_dry_run_does_not_elevate(self):
        with tempfile.TemporaryDirectory() as tmp:
            tool = Path(tmp) / "fake-tool"
            tool.write_text("#!/bin/sh\nprintf '{\"ok\":true}'\n", encoding="utf-8")
            tool.chmod(0o755)
            env = dict(os.environ)
            env["CLOVER_TOOL_PATH"] = tmp
            old = os.environ.get("CLOVER_TOOL_PATH")
            os.environ["CLOVER_TOOL_PATH"] = tmp
            try:
                cmd = bridge.build_command("fake-tool", ["x"], json_mode=True,
                                           dry_run=True, privilege="root")
                self.assertEqual(cmd[0], str(tool))
                self.assertIn("--json", cmd)
                self.assertIn("--dry-run", cmd)
                result = bridge.run_backend("fake-tool", ["x"], json_mode=True,
                                            dry_run=True, privilege="root")
                self.assertTrue(result["ok"])
                self.assertEqual(result["data"], {"ok": True})
            finally:
                if old is None:
                    os.environ.pop("CLOVER_TOOL_PATH", None)
                else:
                    os.environ["CLOVER_TOOL_PATH"] = old

    def test_missing_tool_raises(self):
        with self.assertRaises(Exception) as ctx:
            bridge.build_command("clover-definitely-missing")
        self.assertEqual(getattr(ctx.exception, "code", None), int(ExitCode.NOT_FOUND))


class ShellLibraryTests(unittest.TestCase):
    def test_libclover_helpers(self):
        script = (
            ". '%s'\n"
            "printf '%%s|%%s|%%s\\n' \"$CLOVER_EXIT_USAGE\" \"$(clover_detect_init)\" \"$(clover_json_escape 'a\"b')\"\n"
            "clover_detect_profile\n"
        ) % LIB_SH
        env = dict(os.environ)
        env["CLOVER_PROFILE"] = "server"
        proc = subprocess.run(["bash", "-c", script], capture_output=True, text=True,
                              env=env, check=False)
        self.assertEqual(proc.returncode, 0, proc.stderr)
        lines = proc.stdout.strip().splitlines()
        self.assertIn("a\\\"b", lines[0])
        self.assertIn("server", lines)
        self.assertTrue(proc.stdout.startswith("2|") or "|sysvinit|" in proc.stdout
                        or "|runit|" in proc.stdout or "|unknown|" in proc.stdout)


class LayerCompositionTests(unittest.TestCase):
    def test_compose_check_all(self):
        proc = subprocess.run(
            ["bash", str(REPO_ROOT / "scripts" / "compose-edition.sh"), "--check-all"],
            capture_output=True, text=True, check=False,
        )
        self.assertEqual(proc.returncode, 0, proc.stdout + proc.stderr)

    def test_desktop_composition_has_base_and_de(self):
        proc = subprocess.run(
            ["bash", str(REPO_ROOT / "scripts" / "compose-edition.sh"), "desktop"],
            capture_output=True, text=True, check=False,
        )
        self.assertEqual(proc.returncode, 0, proc.stderr)
        pkgs = proc.stdout.splitlines()
        self.assertIn("sysvinit-core", pkgs)
        self.assertIn("kwin-x11", pkgs)
        self.assertIn("linux-image-amd64", pkgs)
        self.assertEqual(len(pkgs), len(set(pkgs)))


class ThemeAndBrowserDefaultsTests(unittest.TestCase):
    def test_flat_remix_modes_use_breeze_and_local_aurorae(self):
        look = (REPO_ROOT / "packaging" / "clover-magic" / "usr" / "local" / "bin"
                / "clover-look")
        expected = {
            "flat-remix-green-light": (
                "FlatRemixGreen", "Flat-Remix-Green-Light", "Flat-Remix-GTK-Green-Light",
                "Flat-Remix-Solid", "false",
            ),
            "flat-remix-green-dark": (
                "FlatRemixGreenDark", "Flat-Remix-Green-Dark", "Flat-Remix-GTK-Green-Dark",
                "Flat-Remix-Dark-Solid", "true",
            ),
            "flat-remix-green-darkest": (
                "FlatRemixGreenDarkest", "Flat-Remix-Green-Dark", "Flat-Remix-GTK-Green-Darkest",
                "Flat-Remix-Darkest-Solid", "true",
            ),
        }
        for mode, (scheme, icons, gtk, decoration, prefer_dark) in expected.items():
            with self.subTest(mode=mode):
                proc = subprocess.run(
                    ["bash", str(look), "--dry-run", mode],
                    capture_output=True, text=True, check=False,
                    env=dict(os.environ, CLOVER_LANG="en"),
                )
                self.assertEqual(proc.returncode, 0, proc.stderr)
                self.assertIn(f"plasma-apply-colorscheme {scheme}", proc.stdout)
                self.assertIn("plasma-apply-desktoptheme breeze", proc.stdout)
                self.assertIn("--key widgetStyle breeze", proc.stdout)
                self.assertIn(f"__aurorae__svg__{decoration}", proc.stdout)
                self.assertIn(f"gtk-theme-name={gtk} gtk-icon-theme-name={icons}", proc.stdout)
                self.assertIn(f"gtk-application-prefer-dark-theme={prefer_dark}", proc.stdout)
                self.assertNotIn("kvantum.kvconfig", proc.stdout)
                aurorae = (REPO_ROOT / "packaging" / "clover-themes" / "usr" / "share"
                           / "aurorae" / "themes" / decoration)
                self.assertTrue((aurorae / "metadata.desktop").is_file(), decoration)
                self.assertTrue((aurorae / f"{decoration}rc").is_file(), decoration)

    def test_theme_engine_applies_darkest_gtk_and_icons(self):
        engine = (REPO_ROOT / "packaging" / "clover-magic" / "usr" / "lib" / "clover"
                  / "clover_theme.py")
        with tempfile.TemporaryDirectory() as tmp:
            home = Path(tmp) / "home"
            proc = subprocess.run(
                [sys.executable, str(engine), "apply", "--home", str(home),
                 "--mode", "flat-remix-green-darkest"],
                capture_output=True, text=True, check=False,
                env=dict(os.environ, PYTHONDONTWRITEBYTECODE="1"),
            )
            self.assertEqual(proc.returncode, 0, proc.stderr)
            settings = (home / ".config" / "gtk-3.0" / "settings.ini").read_text()
            self.assertIn("gtk-theme-name=Flat-Remix-GTK-Green-Darkest", settings)
            self.assertIn("gtk-icon-theme-name=Flat-Remix-Green-Dark", settings)
            self.assertIn("gtk-application-prefer-dark-theme=true", settings)
            xsettings = (home / ".config" / "xsettingsd" / "xsettingsd.conf").read_text()
            self.assertIn('Net/ThemeName "Flat-Remix-GTK-Green-Darkest"', xsettings)
            self.assertIn('Net/IconThemeName "Flat-Remix-Green-Dark"', xsettings)

    def test_settings_and_offline_help_expose_flat_remix_defaults(self):
        settings = (REPO_ROOT / "packaging" / "clover-magic" / "usr" / "local" / "bin"
                    / "clover-settings")
        help_tool = (REPO_ROOT / "packaging" / "clover-magic" / "usr" / "local" / "bin"
                     / "clover-help")
        with tempfile.TemporaryDirectory() as tmp:
            env = dict(os.environ, XDG_CONFIG_HOME=tmp, CLOVER_LANG="en")
            settings_output = subprocess.run(
                [sys.executable, str(settings), "--text"],
                capture_output=True, text=True, check=False, env=env,
            )
            self.assertEqual(settings_output.returncode, 0, settings_output.stderr)
            for name in ("Flat Remix Green Light (padrão)", "Flat Remix Green Dark",
                         "Flat Remix Green Darkest", "Clover Fluent"):
                self.assertIn(name, settings_output.stdout)

            help_output = subprocess.run(
                [sys.executable, str(help_tool), "--topic", "themes"],
                capture_output=True, text=True, check=False, env=env,
            )
            self.assertEqual(help_output.returncode, 0, help_output.stderr)
            self.assertIn("Flat Remix Green Light is the Clover default", help_output.stdout)
            self.assertNotIn("Clover Breath is the Clover default", help_output.stdout)

    def test_firefox_stable_source_is_ready_before_edition_packages(self):
        setup = (REPO_ROOT / "scripts" / "02-chroot-setup.sh").read_text()
        source_seed = setup.index("packages.mozilla.org.asc")
        source_update = setup.index("Atualizando índices com o repositório oficial assinado")
        edition_install = setup.index("Instala a lista enxuta de pacotes da edição")
        self.assertLess(source_seed, source_update)
        self.assertLess(source_update, edition_install)
        packages = (REPO_ROOT / "config" / "packages.list").read_text().splitlines()
        self.assertIn("firefox", packages)
        self.assertNotIn("firefox-esr", packages)
        policy = REPO_ROOT / "packaging" / "clover-base-config" / "usr" / "lib" / "firefox" / "distribution" / "policies.json"
        self.assertTrue(policy.is_file())


class SecurityPhase3Tests(unittest.TestCase):
    def test_firejail_profiles_and_action_pack(self):
        profiles = REPO_ROOT / "packaging" / "clover-core" / "etc" / "firejail"
        for name in ("clover-firefox.profile", "clover-firefox-esr.profile", "clover-chromium.profile",
                     "clover-thunderbird.profile"):
            text = (profiles / name).read_text(encoding="utf-8")
            self.assertIn("include /etc/firejail/default.profile", text)
            self.assertIn("netfilter", text)
            self.assertIn("caps.drop all", text)
        pack = (REPO_ROOT / "packaging" / "clover-magic" / "usr" / "share"
                / "clover" / "central" / "actions.d" / "60-clover-sandbox.json")
        report = actions.validate_action_file(pack)
        self.assertTrue(report["ok"], report["errors"])
        self.assertGreaterEqual(report["actions"], 2)

    def test_hardening_tool_status_and_dry_run(self):
        tool = (REPO_ROOT / "packaging" / "clover-core" / "usr" / "local" / "bin"
                / "clover-hardening")
        with tempfile.TemporaryDirectory() as tmp:
            env = dict(os.environ, CLOVER_ROOT=tmp, CLOVER_PROFILE="server",
                       CLOVER_LANG="en", PYTHONDONTWRITEBYTECODE="1")
            proc = subprocess.run([sys.executable, str(tool), "apply", "--dry-run", "--json"],
                                  capture_output=True, text=True, env=env, check=False)
            self.assertEqual(proc.returncode, 0, proc.stderr)
            data = json.loads(proc.stdout)
            self.assertTrue(data["ok"])
            self.assertTrue(data["dry_run"])
            self.assertTrue(any("99-clover-hardening.conf" in item for item in data["actions"]))
            self.assertFalse((Path(tmp) / "etc/sysctl.d/99-clover-hardening.conf").exists())
            proc = subprocess.run([sys.executable, str(tool), "status", "--json"],
                                  capture_output=True, text=True, env=env, check=False)
            self.assertEqual(proc.returncode, 0, proc.stderr)
            status = json.loads(proc.stdout)["data"]
            self.assertEqual(status["profile"], "server")
            self.assertIn("sysctl_values", status)

    def test_sandbox_tool_and_profile_integration(self):
        tool = (REPO_ROOT / "packaging" / "clover-core" / "usr" / "local" / "bin"
                / "clover-sandbox")
        env = dict(os.environ, CLOVER_LANG="en", PYTHONDONTWRITEBYTECODE="1")
        proc = subprocess.run([sys.executable, str(tool), "status", "--json"],
                              capture_output=True, text=True, env=env, check=False)
        self.assertEqual(proc.returncode, 0, proc.stderr)
        data = json.loads(proc.stdout)["data"]
        self.assertTrue(all(item["present"] for item in data["profiles"]))
        for browser, profile in (("firefox", "clover-firefox.profile"),
                                 ("firefox-esr", "clover-firefox-esr.profile")):
            proc = subprocess.run([sys.executable, str(tool), "run", browser,
                                   "--dry-run"], capture_output=True, text=True, env=env, check=False)
            self.assertEqual(proc.returncode, 0, proc.stderr)
            self.assertIn(profile, proc.stdout)
            self.assertIn("firejail --profile=", proc.stdout)
        profile_tool = (REPO_ROOT / "packaging" / "clover-magic" / "usr" / "local"
                        / "bin" / "clover-profile").read_text(encoding="utf-8")
        self.assertIn('"sandbox"', profile_tool)
        self.assertIn("clover-sandbox", profile_tool)


class RecoveryPhase4Tests(unittest.TestCase):
    def test_presnapshot_create_list_restore_dryrun(self):
        tool = (REPO_ROOT / "packaging" / "clover-core" / "usr" / "local" / "bin"
                / "clover-presnapshot")
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp) / "root"
            (root / "etc").mkdir(parents=True)
            (root / "etc" / "fstab").write_text("UUID=abc / ext4 defaults 0 1\n", encoding="utf-8")
            env = dict(os.environ, CLOVER_ROOT=str(root),
                       CLOVER_PRESNAPSHOT_DIR=str(Path(tmp) / "snaps"),
                       CLOVER_LANG="en", PYTHONDONTWRITEBYTECODE="1")
            proc = subprocess.run([sys.executable, str(tool), "create", "--reason", "test",
                                   "--json"], capture_output=True, text=True, env=env, check=False)
            self.assertEqual(proc.returncode, 0, proc.stderr)
            data = json.loads(proc.stdout)
            sid = data["snapshot"]["id"]
            self.assertTrue((Path(tmp) / "snaps" / sid / "files" / "etc" / "fstab").is_file())
            proc = subprocess.run([sys.executable, str(tool), "list", "--json"],
                                  capture_output=True, text=True, env=env, check=False)
            self.assertEqual(proc.returncode, 0, proc.stderr)
            self.assertEqual(len(json.loads(proc.stdout)["snapshots"]), 1)
            proc = subprocess.run([sys.executable, str(tool), "restore", sid, "--dry-run",
                                   "--json"], capture_output=True, text=True, env=env, check=False)
            self.assertEqual(proc.returncode, 0, proc.stderr)
            self.assertTrue(any("restore etc/fstab" in a for a in json.loads(proc.stdout)["actions"]))
            hook = (REPO_ROOT / "packaging" / "clover-core" / "etc" / "apt" / "apt.conf.d"
                    / "99clover-presnapshot").read_text(encoding="utf-8")
            self.assertIn("clover-presnapshot", hook)
            for rel in ("packaging/clover-liquorix/usr/local/bin/clover-liquorix",
                        "packaging/clover-magic/usr/local/bin/clover-init"):
                self.assertIn("clover-presnapshot",
                              (REPO_ROOT / rel).read_text(encoding="utf-8"))

    def test_doctor_bundle_sanitized(self):
        import tarfile
        tool = REPO_ROOT / "packaging" / "clover-magic" / "usr" / "local" / "bin" / "clover-doctor"
        with tempfile.TemporaryDirectory() as tmp:
            out = Path(tmp) / "bundle.tar.gz"
            env = dict(os.environ, HOME=tmp, CLOVER_LANG="en", XDG_CONFIG_HOME=tmp)
            proc = subprocess.run(["bash", str(tool), "--bundle", str(out)],
                                  capture_output=True, text=True, env=env, check=False, timeout=120)
            self.assertTrue(out.is_file(), proc.stderr)
            with tarfile.open(out, "r:gz") as tf:
                names = tf.getnames()
                self.assertTrue(any(name.endswith("doctor-report.txt") for name in names))
                report = tf.extractfile("./doctor-report.txt").read().decode("utf-8", "replace")
            self.assertIn("Medictwo", report)
            self.assertRegex(report, r"0\.0\.0\.0|Clover|OK|WARN")
            self.assertNotIn("-----BEGIN ", report)

    def test_rescue_scan_and_repair_dry_run(self):
        tool = REPO_ROOT / "packaging" / "clover-magic" / "usr" / "local" / "bin" / "clover-rescue"
        env = dict(os.environ, CLOVER_LANG="en", PYTHONDONTWRITEBYTECODE="1")
        proc = subprocess.run([sys.executable, str(tool), "--scan", "--json"],
                              capture_output=True, text=True, env=env, check=False)
        self.assertEqual(proc.returncode, 0, proc.stderr)
        data = json.loads(proc.stdout)
        self.assertIn("partitions", data)
        self.assertIn("root_candidate", data)
        proc = subprocess.run([sys.executable, str(tool), "--repair", "--dry-run",
                               "--json", "--target", "/dev/sda2"],
                              capture_output=True, text=True, env=env, check=False)
        self.assertEqual(proc.returncode, 0, proc.stderr)
        plan = json.loads(proc.stdout)
        self.assertTrue(plan["dry_run"])
        self.assertTrue(any("mount /dev/sda2" in a for a in plan["actions"]))
        self.assertTrue(any("update-grub" in a for a in plan["actions"]))
        self.assertTrue(any("rc2.d" in a or "rc*.d" in a or "fstab" in a for a in plan["actions"]))


class UXPhase5Tests(unittest.TestCase):
    def test_look_adaptive_day_night_and_battery(self):
        look = REPO_ROOT / "packaging" / "clover-magic" / "usr" / "local" / "bin" / "clover-look"
        base_env = dict(os.environ, CLOVER_LANG="en", HOME="/tmp", XDG_CONFIG_HOME="/tmp/clover-test-cfg")
        with tempfile.TemporaryDirectory() as tmp:
            env = dict(base_env, HOME=tmp, XDG_CONFIG_HOME=str(Path(tmp) / ".config"),
                       CLOVER_BATTERY_PERCENT="50", CLOVER_BATTERY_STATUS="Discharging")
            proc = subprocess.run(["bash", str(look), "adaptive", "--dry-run", "--json", "--hour", "10"],
                                  capture_output=True, text=True, env=env, check=False)
            self.assertEqual(proc.returncode, 0, proc.stderr)
            data = json.loads(proc.stdout)
            self.assertEqual(data["theme"], "light")
            self.assertFalse(data["battery_saver"])
            proc = subprocess.run(["bash", str(look), "auto", "--dry-run", "--json", "--hour", "22"],
                                  capture_output=True, text=True, env=env, check=False)
            self.assertEqual(proc.returncode, 0, proc.stderr)
            self.assertEqual(json.loads(proc.stdout)["theme"], "dark")
            low = dict(env, CLOVER_BATTERY_PERCENT="10", CLOVER_BATTERY_STATUS="Discharging")
            proc = subprocess.run(["bash", str(look), "battery", "--dry-run", "--json", "--hour", "10"],
                                  capture_output=True, text=True, env=low, check=False)
            self.assertEqual(proc.returncode, 0, proc.stderr)
            plan = json.loads(proc.stdout)
            self.assertTrue(plan["battery_saver"])
            self.assertTrue(any("Compositing" in a and "false" in a for a in plan["actions"]))
            self.assertTrue(any("picom" in a for a in plan["actions"]))

    def test_clover_keys_detection_and_openbox_apply(self):
        tool = (REPO_ROOT / "packaging" / "clover-magic" / "usr" / "local" / "bin" / "clover-keys")
        with tempfile.TemporaryDirectory() as tmp:
            base_env = dict(os.environ, HOME=tmp, CLOVER_LANG="en",
                            XDG_CONFIG_HOME=str(Path(tmp) / ".config"),
                            XDG_DATA_HOME=str(Path(tmp) / ".local" / "share"),
                            XDG_CURRENT_DESKTOP="KDE", PYTHONDONTWRITEBYTECODE="1")
            proc = subprocess.run([sys.executable, str(tool), "status", "--json"],
                                  capture_output=True, text=True, env=base_env, check=False)
            self.assertEqual(proc.returncode, 0, proc.stderr)
            data = json.loads(proc.stdout)
            self.assertEqual(data["de"], "plasma")
            self.assertEqual(data["shortcut"], "Super+/")
            (Path(tmp) / ".config" / "openbox").mkdir(parents=True)
            rc = Path(tmp) / ".config" / "openbox" / "rc.xml"
            rc.write_text("<openbox_config><keyboard></keyboard></openbox_config>\n", encoding="utf-8")
            ob_env = dict(base_env, XDG_CURRENT_DESKTOP="OpenBox")
            proc = subprocess.run([sys.executable, str(tool), "apply", "--dry-run", "--json"],
                                  capture_output=True, text=True, env=ob_env, check=False)
            self.assertEqual(proc.returncode, 0, proc.stderr)
            dry = json.loads(proc.stdout)
            self.assertEqual(dry["de"], "openbox")
            self.assertTrue(dry["dry_run"])
            self.assertNotIn("W-slash", rc.read_text(encoding="utf-8"))
            proc = subprocess.run([sys.executable, str(tool), "apply", "--json"],
                                  capture_output=True, text=True, env=ob_env, check=False)
            self.assertEqual(proc.returncode, 0, proc.stderr)
            self.assertIn("W-slash", rc.read_text(encoding="utf-8"))
            desktop = Path(tmp) / ".local" / "share" / "applications" / "clover-keys.desktop"
            self.assertTrue(desktop.is_file())
            shipped = (REPO_ROOT / "packaging" / "clover-openbox" / "etc" / "skel"
                       / ".config" / "openbox" / "rc.xml").read_text(encoding="utf-8")
            self.assertIn('key="W-slash"', shipped)
            for de in ("Trinity", "TDE"):
                env = dict(base_env, XDG_CURRENT_DESKTOP=de)
                proc = subprocess.run([sys.executable, str(tool), "--json"], capture_output=True,
                                      text=True, env=env, check=False)
                self.assertEqual(proc.returncode, 0, proc.stderr)
                self.assertEqual(json.loads(proc.stdout)["de"], "trinity")

    def test_yogurt_recipes_metapackages_and_lists(self):
        cli = REPO_ROOT / "packaging" / "yogurt" / "usr" / "local" / "bin" / "yogurt"
        env = dict(os.environ, CLOVER_LANG="en", PYTHONDONTWRITEBYTECODE="1")
        proc = subprocess.run([sys.executable, str(cli), "--dry-run", "--json", "recipes", "list"],
                              capture_output=True, text=True, env=env, check=False)
        self.assertEqual(proc.returncode, 0, proc.stderr)
        data = json.loads(proc.stdout)
        names = [item["name"] for item in data["recipes"]]
        self.assertIn("gaming", names)
        self.assertIn("developer", names)
        proc = subprocess.run([sys.executable, str(cli), "--dry-run", "--json",
                               "recipes", "install", "gaming"],
                              capture_output=True, text=True, env=env, check=False)
        self.assertEqual(proc.returncode, 0, proc.stderr)
        plan = json.loads(proc.stdout)
        cmd_text = " ".join(plan["commands"][0][0])
        self.assertIn("apt-get install -y clover-gaming", cmd_text)
        self.assertIn("winetricks", cmd_text)
        proc = subprocess.run([sys.executable, str(cli), "--dry-run", "recipes", "install", "student"],
                              capture_output=True, text=True, env=env, check=False)
        self.assertEqual(proc.returncode, 0, proc.stderr)
        self.assertIn("apt-get install -y", proc.stdout)
        self.assertIn("libreoffice-writer", proc.stdout)


class ReleasePhase6Tests(unittest.TestCase):
    def test_flatpak_and_system_flathub_are_included_in_both_editions(self):
        base_packages = (REPO_ROOT / "config" / "layers" / "00-base-core"
                         / "packages.list").read_text(encoding="utf-8").splitlines()
        self.assertIn("flatpak", base_packages)

        flathub = (REPO_ROOT / "packaging" / "clover-base-config" / "etc" / "flatpak"
                   / "remotes.d" / "flathub.flatpakrepo").read_text(encoding="utf-8")
        self.assertIn("Url=https://dl.flathub.org/repo/", flathub)
        self.assertIn("GPGKey=", flathub)

        setup = (REPO_ROOT / "scripts" / "02-chroot-setup.sh").read_text(encoding="utf-8")
        self.assertIn("flatpak --system remotes --columns=name | grep -Fxq flathub", setup)
        self.assertIn("apt-get purge -y snapd", setup)
        self.assertNotIn("apt-get purge -y snapd flatpak", setup)
        self.assertGreater(setup.index("flatpak --system remotes --columns=name"),
                           setup.index("in_chroot sh -c \"dpkg --force-confnew -i"))

        sucuri = (REPO_ROOT / "packaging" / "clover-magic" / "usr" / "local" / "bin"
                  / "central-clover").read_text(encoding="utf-8")
        self.assertIn('"badge": "Included"', sucuri)
        self.assertIn('"pkgs": ["kde-config-flatpak"]', sucuri)

    def test_welcome_page_does_not_require_a_preexisting_install_partition(self):
        welcome = (REPO_ROOT / "packaging" / "clover-calamares" / "etc" / "calamares"
                   / "modules" / "welcome.conf").read_text(encoding="utf-8")
        requirements = welcome.split("requirements:\n", 1)[1]
        check_entries = requirements.split("    check:\n", 1)[1].split(
            "    required:\n", 1)[0]
        required_entries = requirements.split("    required:\n", 1)[1]

        self.assertIn("requiredStorage: 12", requirements)
        self.assertNotIn("- storage", check_entries)
        self.assertNotIn("- storage", required_entries)
        self.assertIn("- ram", required_entries)
        self.assertIn("- root", required_entries)

    def test_only_desktop_and_summit_are_supported_iso_editions(self):
        compose = REPO_ROOT / "scripts" / "compose-edition.sh"
        check = subprocess.run(["bash", str(compose), "--check-all"], capture_output=True,
                               text=True, check=False)
        self.assertEqual(check.returncode, 0, check.stderr)
        for edition_id in ("lite", "server", "netinstall", "trinity", "openbox"):
            retired = subprocess.run(["bash", str(compose), edition_id], capture_output=True,
                                     text=True, check=False)
            self.assertNotEqual(retired.returncode, 0, edition_id)
        editions = sorted(path.stem for path in (REPO_ROOT / "config/editions").glob("*.env"))
        self.assertEqual(editions, ["desktop", "summit"])

        desktop = (REPO_ROOT / "config/editions/desktop.env").read_text(encoding="utf-8")
        summit = (REPO_ROOT / "config/editions/summit.env").read_text(encoding="utf-8")
        self.assertIn("20-de-plasma6", desktop)
        self.assertIn("20-de-plasma6", summit)
        self.assertIn("10-init-sysvinit", desktop)
        self.assertIn("10-init-openrc", summit)
        makefile = (REPO_ROOT / "Makefile").read_text(encoding="utf-8")
        self.assertIn("EDITIONS     := desktop summit", makefile)
        self.assertIn("build-all: build-summit build", makefile)
        for target in ("build-lite:", "build-server:", "build-netinstall:",
                       "build-trinity:", "build-openbox:"):
            self.assertNotIn(target, makefile)
        workflows = list((REPO_ROOT / ".github/workflows").glob("build-iso*.yml"))
        self.assertEqual(sorted(path.name for path in workflows),
                         ["build-iso-summit.yml", "build-iso.yml"])

    def test_reproducible_build_and_workflow(self):
        build = (REPO_ROOT / "scripts/build.sh").read_text(encoding="utf-8")
        iso = (REPO_ROOT / "scripts/03-build-iso.sh").read_text(encoding="utf-8")
        pkgs = (REPO_ROOT / "scripts/make-local-pkgs.sh").read_text(encoding="utf-8")
        self.assertIn("SOURCE_DATE_EPOCH", build)
        self.assertIn("SOURCE_DATE_EPOCH", iso)
        self.assertIn("SOURCE_DATE_EPOCH", pkgs)
        self.assertIn("-Xcompression-level", iso)
        self.assertIn("-all-time", iso)
        self.assertIn("-volume_date", iso)
        self.assertIn("-alter_date_r", iso)
        self.assertIn("-processors", iso)
        lint = (REPO_ROOT / ".github/workflows/lint.yml").read_text(encoding="utf-8")
        self.assertIn("alfa-27.01", lint)
        self.assertIn("compose-edition.sh --check-all", lint)
        self.assertNotIn("grep -q '^build-lite:'", lint)
        self.assertIn("SOURCE_DATE_EPOCH", lint)

    def test_legacy_packages_remain_available_without_entering_official_images(self):
        script = (REPO_ROOT / "scripts/make-local-pkgs.sh").read_text(encoding="utf-8")
        self.assertIn("Keep compatibility packages available in APT", script)
        chroot_setup = (REPO_ROOT / "scripts/02-chroot-setup.sh").read_text(encoding="utf-8")
        self.assertIn('REL_PKG="clover-${CLOVER_EDITION}-release"', chroot_setup)
        self.assertIn('LOCAL_DEBS="$LOCAL_DEBS /tmp/${REL_PKG}_*.deb"', chroot_setup)
        for package in ("clover-server-release", "clover-trinity-release",
                        "clover-summit-trinity-release", "clover-openbox-release",
                        "clover-summit-openbox-release", "clover-trinity", "clover-openbox"):
            control = REPO_ROOT / f"packaging/{package}/DEBIAN/control"
            self.assertTrue(control.is_file(), package)
        for edition_id in ("desktop", "summit"):
            control = (REPO_ROOT / f"packaging/clover-{edition_id}-release/DEBIAN/control")
            self.assertTrue(control.is_file(), edition_id)


class BootThemeTests(unittest.TestCase):
    """GRUB (EndeavourOS layout + Coast of Emerald + Clover logo) and Plymouth."""

    GRUB = (REPO_ROOT / "packaging" / "clover-base-config" / "boot" / "grub"
            / "themes" / "clover")
    PLY = REPO_ROOT / "packaging" / "clover-plymouth"
    THEME = PLY / "usr" / "share" / "plymouth" / "themes" / "clover"
    FEED = PLY / "usr" / "lib" / "clover" / "clover-plymouth-feed"

    def test_grub_theme_integration(self):
        theme = (self.GRUB / "theme.txt").read_text()
        self.assertIn('desktop-image: "background.jpg"', theme)
        self.assertIn('desktop-color: "#0a1822"', theme)
        self.assertIn('text = "Clover GNU/Linux"', theme)
        self.assertIn('selected_item_pixmap_style = "select_*.png"', theme)
        self.assertIn('terminal-box: "terminal_box_*.png"', theme)
        for bad in ("Bamboo", "Breath", "SysVinit", "Alfredo"):
            self.assertNotIn(bad, theme)
        for pat in ("menu", "select", "terminal_box"):
            for side in ("c", "n", "s", "e", "w", "nw", "ne", "sw", "se"):
                png = self.GRUB / f"{pat}_{side}.png"
                self.assertTrue(png.is_file(), png)
                self.assertGreater(png.stat().st_size, 20, png)
        self.assertGreater((self.GRUB / "background.jpg").stat().st_size, 20000)
        self.assertGreater((self.GRUB / "clover-logo.png").stat().st_size, 1000)
        self.assertIn("GNU GENERAL PUBLIC LICENSE",
                      (self.GRUB / "LICENSE-endeavouros").read_text())
        self.assertIn("EndeavourOS", (self.GRUB / "README.md").read_text())

    def test_plymouth_theme_assets(self):
        ply = (self.THEME / "clover.plymouth").read_text()
        self.assertIn("ModuleName=script", ply)
        self.assertIn("ScriptFile=/usr/share/plymouth/themes/clover/clover.script", ply)
        script = (self.THEME / "clover.script").read_text()
        for token in ("logo.png", "SetUpdateStatusFunction", "SetDisplayMessageFunction",
                      "spinner_frames", "Image.Text", "sysvinit", "runit"):
            self.assertIn(token, script)
        for forbidden in ("progress-", "loop-progress-", "box.png", "bullet.png",
                          "entry.png", "lock.png", "biglinux"):
            self.assertNotIn(forbidden, script)
        imgs = self.THEME / "images"
        self.assertEqual(sorted(p.name for p in imgs.iterdir()), ["logo.png"])
        self.assertGreater((imgs / "logo.png").stat().st_size, 1000)
        self.assertFalse((self.PLY / "usr/share/licenses").exists())
        for path in self.PLY.rglob("*"):
            if path.is_file() and path.suffix in (".md", ".py", ".sh", ".script"):
                self.assertNotIn("biglinux", path.read_text(errors="ignore").lower(), path)
        self.assertNotIn("biglinux", (self.PLY / "DEBIAN" / "control").read_text().lower())
        self.assertTrue((self.PLY / "etc/init.d/clover-plymouth-status").is_file())
        self.assertTrue((self.PLY / "etc/sv/clover-plymouth-status/run").is_file())

    def _fake_plymouth(self, tmp):
        binp = tmp / "plymouth"
        log = tmp / "calls.log"
        binp.write_text(
            "#!/bin/sh\n"
            "if [ \"$1\" = --ping ]; then exit 0; fi\n"
            "printf '%s\\n' \"$*\" >> \"$FAKE_LOG\"\n"
        )
        binp.chmod(0o755)
        return binp, log

    def test_plymouth_feed_sysvinit(self):
        with tempfile.TemporaryDirectory() as td:
            tmp = Path(td)
            binp, log = self._fake_plymouth(tmp)
            rc = tmp / "rcS"
            rc.mkdir()
            (rc / "S01networking").symlink_to("/bin/true")
            env = dict(os.environ, CLOVER_PLYMOUTH_BIN=str(binp),
                       FAKE_LOG=str(log), CLOVER_INIT_OVERRIDE="sysvinit",
                       CLOVER_RC_DIRS=str(rc), CLOVER_PLYMOUTH_ONCE="1")
            proc = subprocess.run(["/bin/sh", str(self.FEED), "watch", "5"],
                                  env=env, capture_output=True, text=True, check=False)
            self.assertEqual(proc.returncode, 0, proc.stderr)
            calls = log.read_text()
            self.assertIn("sysvinit: running /etc/init.d/networking start", calls)

    def test_plymouth_feed_runit(self):
        with tempfile.TemporaryDirectory() as td:
            tmp = Path(td)
            binp, log = self._fake_plymouth(tmp)
            svdir = tmp / "service"
            (svdir / "NetworkManager").mkdir(parents=True)
            env = dict(os.environ, CLOVER_PLYMOUTH_BIN=str(binp),
                       FAKE_LOG=str(log), CLOVER_INIT_OVERRIDE="runit",
                       CLOVER_RUNIT_DIR=str(svdir), CLOVER_PLYMOUTH_ONCE="1")
            proc = subprocess.run(["/bin/sh", str(self.FEED), "watch", "5"],
                                  env=env, capture_output=True, text=True, check=False)
            self.assertEqual(proc.returncode, 0, proc.stderr)
            calls = log.read_text()
            self.assertIn("runit: supervising", calls)
            self.assertIn("runit: sv status", calls)
            self.assertIn("NetworkManager", calls)
            proc = subprocess.run(["/bin/sh", str(self.FEED), "status", "hello"],
                                  env=env, capture_output=True, text=True, check=False)
            self.assertEqual(proc.returncode, 0, proc.stderr)
            self.assertIn("runit: hello", log.read_text())

    def test_plymouth_wiring(self):
        control = (self.PLY / "DEBIAN" / "control").read_text()
        self.assertIn("Package: clover-plymouth", control)
        self.assertIn("Version: 27.01.9~alfa", control)
        self.assertIn("Depends: plymouth", control)
        chroot = (REPO_ROOT / "scripts" / "02-chroot-setup.sh").read_text()
        self.assertIn("clover-plymouth_*.deb", chroot)
        self.assertIn("clover-plymouth", chroot)
        compose = REPO_ROOT / "scripts" / "compose-edition.sh"
        for edition_id in ("desktop", "summit"):
            packages = subprocess.run(["bash", str(compose), edition_id], capture_output=True,
                                      text=True, check=False)
            self.assertEqual(packages.returncode, 0, packages.stderr)
            self.assertIn("plymouth", packages.stdout.splitlines())
        init_tool = (REPO_ROOT / "packaging" / "clover-magic" / "usr" / "local"
                     / "bin" / "clover-init").read_text()
        self.assertIn("/etc/sv/clover-plymouth-status", init_tool)
        build_repo = (REPO_ROOT / "scripts" / "build-repo.sh").read_text()
        self.assertIn("clover-plymouth", build_repo)


if __name__ == "__main__":
    unittest.main()
