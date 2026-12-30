"""Unit tests for wolf-fi-core, libwolf_fi.sh, the wolf-fi CLI and session mode."""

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
CORE_LIB = REPO_ROOT / "packaging" / "wolf-fi-core" / "usr" / "lib" / "wolf-fi"
WOLF_FI_BIN = REPO_ROOT / "packaging" / "wolf-fi-core" / "usr" / "local" / "bin" / "wolf-fi"
LIB_SH = CORE_LIB / "libwolf_fi.sh"
SESSION_HELPER = (REPO_ROOT / "packaging" / "wolf-fi-base-config" / "usr" / "lib"
                  / "wolf-fi" / "wolf-fi-session-mode")

if str(CORE_LIB) not in sys.path:
    sys.path.insert(0, str(CORE_LIB))

from wolf_fi_core import actions, bridge, edition  # noqa: E402
from wolf_fi_core.errors import ExitCode  # noqa: E402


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
        pack = (REPO_ROOT / "packaging" / "wolf-fi-magic" / "usr" / "share"
                / "wolf-fi" / "central" / "actions.d" / "50-wolf-fi-modern.json")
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
        self.assertEqual(edition.detect_profile({}, {"WOLF_FI_EDITION": "desktop"}), "desktop")
        self.assertEqual(edition.detect_profile({}, {"WOLF_FI_EDITION": "server"}), "server")
        self.assertEqual(edition.detect_profile({}, {"WOLF_FI_EDITION": "summit"}), "summit")
        self.assertEqual(edition.detect_profile({}, {"WOLF_FI_EDITION": "netinstall"}), "netinstall")

    def test_detect_profile_from_release_data(self):
        data = {"WOLF_FI_EDITION": "summit", "NAME": "Wolf-Fi Summit"}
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
            "WOLF_FI_PROFILE": "desktop",
            "WOLF_FI_EDITION": "desktop",
            "WOLF_FI_LANG": "en",
            "WOLF_FI_LOG_DIR": self.tmp,
            "PYTHONDONTWRITEBYTECODE": "1",
        })
        if extra_env:
            env.update(extra_env)
        return subprocess.run(
            [sys.executable, str(WOLF_FI_BIN)] + list(args),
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
            "WOLF_FI_PROFILE": "summit", "WOLF_FI_EDITION": "summit",
            "WOLF_FI_FORCE_FUN": "1",
        })
        self.assertEqual(proc.returncode, 0, proc.stderr)
        logo = (REPO_ROOT / "wolf-fi-linux-logo.txt").read_text(encoding="utf-8").strip().splitlines()[0]
        self.assertNotIn(logo, proc.stdout)

    def test_status_fun_banner_on_desktop(self):
        proc = self.run_cli("status", "--fun", extra_env={"WOLF_FI_FORCE_FUN": "1"})
        self.assertEqual(proc.returncode, 0, proc.stderr)
        logo = (REPO_ROOT / "wolf-fi-ascii.txt").read_text(encoding="utf-8").strip().splitlines()[0]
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
        tool = fake_dir / "wolf-fi-init"
        tool.write_text(
            "#!/bin/sh\n"
            "for a in \"$@\"; do printf '%s ' \"$a\"; done\n"
            "printf '\\n'\n",
            encoding="utf-8",
        )
        tool.chmod(0o755)
        proc = self.run_cli("init", "status", "--dry-run", "--json",
                            extra_env={"WOLF_FI_TOOL_PATH": str(fake_dir)})
        self.assertEqual(proc.returncode, 0, proc.stderr)
        data = json.loads(proc.stdout)
        self.assertTrue(data["ok"])
        self.assertEqual(data["tool"], "wolf-fi-init")
        self.assertTrue(data["dry_run"])
        self.assertIn("--dry-run", data["command"])

    def test_log_written(self):
        self.run_cli("version")
        log_file = Path(self.tmp) / "wolf-fi.log"
        self.assertTrue(log_file.is_file())
        line = json.loads(log_file.read_text(encoding="utf-8").splitlines()[-1])
        self.assertEqual(line["tool"], "wolf-fi")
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
        (conf / "10-wolf-fi.conf").write_text("Session=plasmax11.desktop\n", encoding="utf-8")
        self.helper = SESSION_HELPER

    def tearDown(self):
        self._tmp.cleanup()

    def run_helper(self, *args):
        env = dict(os.environ)
        env["WOLF_FI_ROOT"] = str(self.root)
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
        self.assertTrue((self.sessions / "plasma.desktop.wolf-fi-disabled").exists())
        self.assertEqual((self.root / "etc" / "wolf-fi" / "session-mode").read_text().strip(), "x11")
        conf = (self.root / "etc" / "sddm.conf.d" / "10-wolf-fi.conf").read_text()
        self.assertIn("Session=plasmax11.desktop", conf)

        proc = self.run_helper("wayland", "--json")
        self.assertEqual(proc.returncode, 0, proc.stderr)
        data = json.loads(proc.stdout)
        self.assertEqual(data["mode"], "wayland")
        self.assertTrue((self.sessions / "plasma.desktop").exists())
        conf = (self.root / "etc" / "sddm.conf.d" / "10-wolf-fi.conf").read_text()
        self.assertIn("Session=plasma.desktop", conf)

    def test_dry_run_changes_nothing(self):
        proc = self.run_helper("x11", "--dry-run", "--json")
        self.assertEqual(proc.returncode, 0, proc.stderr)
        data = json.loads(proc.stdout)
        self.assertTrue(data["dry_run"])
        self.assertIn("hide", data["actions"])
        self.assertTrue((self.sessions / "plasma.desktop").exists())
        self.assertFalse((self.sessions / "plasma.desktop.wolf-fi-disabled").exists())

    def test_cli_session_status_via_helper(self):
        env = dict(os.environ)
        env["WOLF_FI_SESSION_HELPER"] = str(self.helper)
        env["WOLF_FI_ROOT"] = str(self.root)
        env["WOLF_FI_LOG_DIR"] = str(self.root / "log")
        proc = subprocess.run(
            [sys.executable, str(WOLF_FI_BIN), "session", "status", "--json"],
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
            env["WOLF_FI_TOOL_PATH"] = tmp
            old = os.environ.get("WOLF_FI_TOOL_PATH")
            os.environ["WOLF_FI_TOOL_PATH"] = tmp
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
                    os.environ.pop("WOLF_FI_TOOL_PATH", None)
                else:
                    os.environ["WOLF_FI_TOOL_PATH"] = old

    def test_missing_tool_raises(self):
        with self.assertRaises(Exception) as ctx:
            bridge.build_command("wolf-fi-definitely-missing")
        self.assertEqual(getattr(ctx.exception, "code", None), int(ExitCode.NOT_FOUND))


class ShellLibraryTests(unittest.TestCase):
    def test_libwolf_fi_helpers(self):
        script = (
            ". '%s'\n"
            "printf '%%s|%%s|%%s\\n' \"$WOLF_FI_EXIT_USAGE\" \"$(wolf_fi_detect_init)\" \"$(wolf_fi_json_escape 'a\"b')\"\n"
            "wolf_fi_detect_profile\n"
        ) % LIB_SH
        env = dict(os.environ)
        env["WOLF_FI_PROFILE"] = "server"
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


class SecurityPhase3Tests(unittest.TestCase):
    def test_firejail_profiles_and_action_pack(self):
        profiles = REPO_ROOT / "packaging" / "wolf-fi-core" / "etc" / "firejail"
        for name in ("wolf-fi-firefox-esr.profile", "wolf-fi-chromium.profile",
                     "wolf-fi-thunderbird.profile"):
            text = (profiles / name).read_text(encoding="utf-8")
            self.assertIn("include /etc/firejail/default.profile", text)
            self.assertIn("netfilter", text)
            self.assertIn("caps.drop all", text)
        pack = (REPO_ROOT / "packaging" / "wolf-fi-magic" / "usr" / "share"
                / "wolf-fi" / "central" / "actions.d" / "60-wolf-fi-sandbox.json")
        report = actions.validate_action_file(pack)
        self.assertTrue(report["ok"], report["errors"])
        self.assertGreaterEqual(report["actions"], 2)

    def test_hardening_tool_status_and_dry_run(self):
        tool = (REPO_ROOT / "packaging" / "wolf-fi-core" / "usr" / "local" / "bin"
                / "wolf-fi-hardening")
        with tempfile.TemporaryDirectory() as tmp:
            env = dict(os.environ, WOLF_FI_ROOT=tmp, WOLF_FI_PROFILE="server",
                       WOLF_FI_LANG="en", PYTHONDONTWRITEBYTECODE="1")
            proc = subprocess.run([sys.executable, str(tool), "apply", "--dry-run", "--json"],
                                  capture_output=True, text=True, env=env, check=False)
            self.assertEqual(proc.returncode, 0, proc.stderr)
            data = json.loads(proc.stdout)
            self.assertTrue(data["ok"])
            self.assertTrue(data["dry_run"])
            self.assertTrue(any("99-wolf-fi-hardening.conf" in item for item in data["actions"]))
            self.assertFalse((Path(tmp) / "etc/sysctl.d/99-wolf-fi-hardening.conf").exists())
            proc = subprocess.run([sys.executable, str(tool), "status", "--json"],
                                  capture_output=True, text=True, env=env, check=False)
            self.assertEqual(proc.returncode, 0, proc.stderr)
            status = json.loads(proc.stdout)["data"]
            self.assertEqual(status["profile"], "server")
            self.assertIn("sysctl_values", status)

    def test_sandbox_tool_and_profile_integration(self):
        tool = (REPO_ROOT / "packaging" / "wolf-fi-core" / "usr" / "local" / "bin"
                / "wolf-fi-sandbox")
        env = dict(os.environ, WOLF_FI_LANG="en", PYTHONDONTWRITEBYTECODE="1")
        proc = subprocess.run([sys.executable, str(tool), "status", "--json"],
                              capture_output=True, text=True, env=env, check=False)
        self.assertEqual(proc.returncode, 0, proc.stderr)
        data = json.loads(proc.stdout)["data"]
        self.assertTrue(all(item["present"] for item in data["profiles"]))
        proc = subprocess.run([sys.executable, str(tool), "run", "firefox-esr",
                               "--dry-run"], capture_output=True, text=True, env=env, check=False)
        self.assertEqual(proc.returncode, 0, proc.stderr)
        self.assertIn("firejail --profile=", proc.stdout)
        profile_tool = (REPO_ROOT / "packaging" / "wolf-fi-magic" / "usr" / "local"
                        / "bin" / "wolf-fi-profile").read_text(encoding="utf-8")
        self.assertIn('"sandbox"', profile_tool)
        self.assertIn("wolf-fi-sandbox", profile_tool)


class RecoveryPhase4Tests(unittest.TestCase):
    def test_presnapshot_create_list_restore_dryrun(self):
        tool = (REPO_ROOT / "packaging" / "wolf-fi-core" / "usr" / "local" / "bin"
                / "wolf-fi-presnapshot")
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp) / "root"
            (root / "etc").mkdir(parents=True)
            (root / "etc" / "fstab").write_text("UUID=abc / ext4 defaults 0 1\n", encoding="utf-8")
            env = dict(os.environ, WOLF_FI_ROOT=str(root),
                       WOLF_FI_PRESNAPSHOT_DIR=str(Path(tmp) / "snaps"),
                       WOLF_FI_LANG="en", PYTHONDONTWRITEBYTECODE="1")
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
            hook = (REPO_ROOT / "packaging" / "wolf-fi-core" / "etc" / "apt" / "apt.conf.d"
                    / "99wolf-fi-presnapshot").read_text(encoding="utf-8")
            self.assertIn("wolf-fi-presnapshot", hook)
            for rel in ("packaging/wolf-fi-liquorix/usr/local/bin/wolf-fi-liquorix",
                        "packaging/wolf-fi-magic/usr/local/bin/wolf-fi-init"):
                self.assertIn("wolf-fi-presnapshot",
                              (REPO_ROOT / rel).read_text(encoding="utf-8"))

    def test_doctor_bundle_sanitized(self):
        import tarfile
        tool = REPO_ROOT / "packaging" / "wolf-fi-magic" / "usr" / "local" / "bin" / "wolf-fi-doctor"
        with tempfile.TemporaryDirectory() as tmp:
            out = Path(tmp) / "bundle.tar.gz"
            env = dict(os.environ, HOME=tmp, WOLF_FI_LANG="en", XDG_CONFIG_HOME=tmp)
            proc = subprocess.run(["bash", str(tool), "--bundle", str(out)],
                                  capture_output=True, text=True, env=env, check=False, timeout=120)
            self.assertTrue(out.is_file(), proc.stderr)
            with tarfile.open(out, "r:gz") as tf:
                names = tf.getnames()
                self.assertTrue(any(name.endswith("doctor-report.txt") for name in names))
                report = tf.extractfile("./doctor-report.txt").read().decode("utf-8", "replace")
            self.assertIn("Medictwo", report)
            self.assertRegex(report, r"0\.0\.0\.0|Wolf-Fi|OK|WARN")
            self.assertNotIn("-----BEGIN ", report)

    def test_rescue_scan_and_repair_dry_run(self):
        tool = REPO_ROOT / "packaging" / "wolf-fi-magic" / "usr" / "local" / "bin" / "wolf-fi-rescue"
        env = dict(os.environ, WOLF_FI_LANG="en", PYTHONDONTWRITEBYTECODE="1")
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
        look = REPO_ROOT / "packaging" / "wolf-fi-magic" / "usr" / "local" / "bin" / "wolf-fi-look"
        base_env = dict(os.environ, WOLF_FI_LANG="en", HOME="/tmp", XDG_CONFIG_HOME="/tmp/wolf-fi-test-cfg")
        with tempfile.TemporaryDirectory() as tmp:
            env = dict(base_env, HOME=tmp, XDG_CONFIG_HOME=str(Path(tmp) / ".config"),
                       WOLF_FI_BATTERY_PERCENT="50", WOLF_FI_BATTERY_STATUS="Discharging")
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
            low = dict(env, WOLF_FI_BATTERY_PERCENT="10", WOLF_FI_BATTERY_STATUS="Discharging")
            proc = subprocess.run(["bash", str(look), "battery", "--dry-run", "--json", "--hour", "10"],
                                  capture_output=True, text=True, env=low, check=False)
            self.assertEqual(proc.returncode, 0, proc.stderr)
            plan = json.loads(proc.stdout)
            self.assertTrue(plan["battery_saver"])
            self.assertTrue(any("Compositing" in a and "false" in a for a in plan["actions"]))
            self.assertTrue(any("picom" in a for a in plan["actions"]))

    def test_wolf_fi_keys_detection(self):
        tool = (REPO_ROOT / "packaging" / "wolf-fi-magic" / "usr" / "local" / "bin" / "wolf-fi-keys")
        with tempfile.TemporaryDirectory() as tmp:
            base_env = dict(os.environ, HOME=tmp, WOLF_FI_LANG="en",
                            XDG_CONFIG_HOME=str(Path(tmp) / ".config"),
                            XDG_DATA_HOME=str(Path(tmp) / ".local" / "share"),
                            XDG_CURRENT_DESKTOP="KDE", PYTHONDONTWRITEBYTECODE="1")
            proc = subprocess.run([sys.executable, str(tool), "status", "--json"],
                                  capture_output=True, text=True, env=base_env, check=False)
            self.assertEqual(proc.returncode, 0, proc.stderr)
            data = json.loads(proc.stdout)
            self.assertEqual(data["de"], "plasma")
            self.assertEqual(data["shortcut"], "Super+/")
            # KDE-only editions: no OpenBox or Trinity backend ships any more.
            for removed in ("wolf-fi-openbox", "wolf-fi-trinity", "wolf-fi-dotfiles"):
                self.assertFalse((REPO_ROOT / "packaging" / removed).exists(), removed)

    def test_yogurt_recipes_metapackages_and_lists(self):
        cli = REPO_ROOT / "packaging" / "yogurt" / "usr" / "local" / "bin" / "yogurt"
        env = dict(os.environ, WOLF_FI_LANG="en", PYTHONDONTWRITEBYTECODE="1")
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
        self.assertIn("apt-get install -y wolf-fi-gaming", cmd_text)
        self.assertIn("winetricks", cmd_text)
        proc = subprocess.run([sys.executable, str(cli), "--dry-run", "recipes", "install", "student"],
                              capture_output=True, text=True, env=env, check=False)
        self.assertEqual(proc.returncode, 0, proc.stderr)
        self.assertIn("apt-get install -y", proc.stdout)
        self.assertIn("libreoffice-writer", proc.stdout)


class ReleasePhase6Tests(unittest.TestCase):
    def test_kde_only_editions(self):
        compose = REPO_ROOT / "scripts" / "compose-edition.sh"
        check = subprocess.run(["bash", str(compose), "--check-all"], capture_output=True,
                               text=True, check=False)
        self.assertEqual(check.returncode, 0, check.stdout + check.stderr)
        for ed in ("desktop", "summit", "server", "netinstall"):
            self.assertTrue((REPO_ROOT / f"config/editions/{ed}.env").is_file(), ed)
        for removed in ("lite", "summit-lite", "trinity", "summit-trinity",
                        "openbox", "summit-openbox"):
            self.assertFalse((REPO_ROOT / f"config/editions/{removed}.env").exists(), removed)
            self.assertFalse((REPO_ROOT / f"config/packages-{removed}.list").exists(), removed)
        desktop = subprocess.run(["bash", str(compose), "desktop"], capture_output=True,
                                 text=True, check=False)
        self.assertEqual(desktop.returncode, 0, desktop.stderr)
        self.assertIn("kde-plasma-desktop", desktop.stdout)
        self.assertNotIn("tdebase-trinity", desktop.stdout)
        self.assertNotIn("openbox", desktop.stdout.splitlines())
        makefile = (REPO_ROOT / "Makefile").read_text(encoding="utf-8")
        for target in ("build:", "build-summit:", "build-server:", "build-netinstall:"):
            self.assertIn(target, makefile)
        for iso in ("wolf-fi-server-amd64.iso",):
            self.assertIn(iso, makefile)
        self.assertNotIn("build-lite", makefile)

    def test_reproducible_build_and_workflow(self):
        build = (REPO_ROOT / "scripts/build.sh").read_text(encoding="utf-8")
        iso = (REPO_ROOT / "scripts/03-build-iso.sh").read_text(encoding="utf-8")
        pkgs = (REPO_ROOT / "scripts/make-local-pkgs.sh").read_text(encoding="utf-8")
        self.assertIn("SOURCE_DATE_EPOCH", build)
        self.assertIn("SOURCE_DATE_EPOCH", iso)
        self.assertIn("SOURCE_DATE_EPOCH", pkgs)
        self.assertIn("-Xcompression-level", iso)
        self.assertIn("-all-time", iso)
        self.assertIn("--modification-date", iso)
        self.assertIn("-processors", iso)
        lint = (REPO_ROOT / ".github/workflows/lint.yml").read_text(encoding="utf-8")
        self.assertIn("alfa-27.01", lint)
        self.assertIn("SOURCE_DATE_EPOCH", lint)
        self.assertNotIn("build-lite", lint)

    def test_desktop_release_packages(self):
        for rel in ("desktop", "summit", "server"):
            control = (REPO_ROOT / f"packaging/wolf-fi-{rel}-release/DEBIAN/control").read_text(encoding="utf-8")
            self.assertIn("Version: 27.01.9~alfa", control)
            self.assertIn("Provides: wolf-fi-release", control)
        for removed in ("wolf-fi-lite-release", "wolf-fi-summit-lite-release",
                        "wolf-fi-trinity-release", "wolf-fi-summit-trinity-release",
                        "wolf-fi-openbox-release", "wolf-fi-summit-openbox-release"):
            self.assertFalse((REPO_ROOT / "packaging" / removed).exists(), removed)
        self.assertTrue((REPO_ROOT / "REFACTOR_SUMMARY.md").is_file())
        summary = (REPO_ROOT / "REFACTOR_SUMMARY.md").read_text(encoding="utf-8")
        self.assertIn("SOURCE_DATE_EPOCH", summary)


class BootThemeTests(unittest.TestCase):
    """GRUB (Pop!_OS grub-theme layout + Wolf-Fi logo) and Plymouth."""

    GRUB = (REPO_ROOT / "packaging" / "wolf-fi-base-config" / "boot" / "grub"
            / "themes" / "wolf-fi")
    PLY = REPO_ROOT / "packaging" / "wolf-fi-plymouth"
    THEME = PLY / "usr" / "share" / "plymouth" / "themes" / "wolf-fi"
    FEED = PLY / "usr" / "lib" / "wolf-fi" / "wolf-fi-plymouth-feed"

    def test_grub_theme_integration(self):
        theme = (self.GRUB / "theme.txt").read_text()
        self.assertIn('desktop-image: "background.png"', theme)
        self.assertIn('desktop-color: "#191d26"', theme)
        self.assertIn('file = "logo.png"', theme)
        self.assertIn('text = "Wolf-Fi OS"', theme)
        self.assertIn('selected_item_pixmap_style = "select_*.png"', theme)
        self.assertIn('font = "Unifont Regular 16"', theme)
        # Layout: small centered logo above a centered menu (fixed pixel size).
        self.assertIn('left = 50%-48', theme)
        self.assertIn('top = 10%', theme)
        self.assertIn('width = 96', theme)
        self.assertIn('height = 96', theme)
        self.assertIn('left = 50%-260', theme)
        self.assertIn('width = 520', theme)
        self.assertNotIn('left = 50%-50', theme)
        self.assertNotIn('left = 50%-240', theme)
        for bad in ("Bamboo", "Breath", "Alfredo", "zilla"):
            self.assertNotIn(bad, theme)
        for side in ("c", "n", "s", "e", "w", "nw", "ne", "sw", "se"):
            png = self.GRUB / f"select_{side}.png"
            self.assertTrue(png.is_file(), png)
            self.assertGreater(png.stat().st_size, 20, png)
        self.assertGreater((self.GRUB / "background.png").stat().st_size, 1000)
        self.assertGreater((self.GRUB / "logo.png").stat().st_size, 1000)
        self.assertEqual((self.GRUB / "wolf-fi-logo.png").read_bytes(),
                         (REPO_ROOT / "wolf-fi-linux-logo.png").read_bytes())
        self.assertTrue((self.GRUB / "font.pf2").is_file())
        self.assertIn("GNU GENERAL PUBLIC LICENSE",
                      (self.GRUB / "LICENSE-pop").read_text())
        self.assertIn("Pop", (self.GRUB / "README.md").read_text())

    def test_plymouth_theme_assets(self):
        ply = (self.THEME / "wolf-fi.plymouth").read_text()
        self.assertIn("ModuleName=two-step", ply)
        self.assertIn("ImageDir=/usr/share/plymouth/themes/wolf-fi", ply)
        self.assertFalse((self.THEME / "wolf-fi.script").exists())
        header = self.THEME / "header-image.png"
        self.assertTrue(header.is_file())
        self.assertGreater(header.stat().st_size, 1000)
        for asset in ("bgrt-fallback.png", "bullet.png", "capslock.png", "cursor.png",
                      "endcap.png", "entry.png", "lock.png", "progress_bar.png",
                      "return.png"):
            self.assertTrue((self.THEME / asset).is_file(), asset)
        self.assertFalse((self.PLY / "usr/share/licenses").exists())
        for path in self.PLY.rglob("*"):
            if path.is_file() and path.suffix in (".md", ".py", ".sh", ".script"):
                self.assertNotIn("biglinux", path.read_text(errors="ignore").lower(), path)
        self.assertNotIn("biglinux", (self.PLY / "DEBIAN" / "control").read_text().lower())
        self.assertTrue((self.PLY / "etc/init.d/wolf-fi-plymouth-status").is_file())
        self.assertTrue((self.PLY / "etc/sv/wolf-fi-plymouth-status/run").is_file())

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
            env = dict(os.environ, WOLF_FI_PLYMOUTH_BIN=str(binp),
                       FAKE_LOG=str(log), WOLF_FI_INIT_OVERRIDE="sysvinit",
                       WOLF_FI_RC_DIRS=str(rc), WOLF_FI_PLYMOUTH_ONCE="1")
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
            env = dict(os.environ, WOLF_FI_PLYMOUTH_BIN=str(binp),
                       FAKE_LOG=str(log), WOLF_FI_INIT_OVERRIDE="runit",
                       WOLF_FI_RUNIT_DIR=str(svdir), WOLF_FI_PLYMOUTH_ONCE="1")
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
        self.assertIn("Package: wolf-fi-plymouth", control)
        self.assertIn("Version: 27.01.9~alfa", control)
        self.assertIn("Depends: plymouth", control)
        chroot = (REPO_ROOT / "scripts" / "02-chroot-setup.sh").read_text()
        self.assertIn("wolf-fi-plymouth_*.deb", chroot)
        self.assertIn("wolf-fi-plymouth", chroot)
        layers = REPO_ROOT / "config" / "layers"
        for layer in ("20-de-plasma6", "25-netinstall"):
            self.assertIn("plymouth",
                          (layers / layer / "packages.list").read_text().splitlines())
        self.assertNotIn("plymouth",
                         (REPO_ROOT / "config" / "packages-server.list").read_text().splitlines())
        init_tool = (REPO_ROOT / "packaging" / "wolf-fi-magic" / "usr" / "local"
                     / "bin" / "wolf-fi-init").read_text()
        self.assertIn("/etc/sv/wolf-fi-plymouth-status", init_tool)
        build_repo = (REPO_ROOT / "scripts" / "build-repo.sh").read_text()
        self.assertIn("wolf-fi-plymouth", build_repo)


class CloverMigrationTests(unittest.TestCase):
    """wolf-fi-migrate-from-clover: Clover -> Wolf-Fi OS migration (no root)."""

    SCRIPT = REPO_ROOT / "packaging" / "wolf-fi-magic" / "usr" / "local" / "bin" / "wolf-fi-migrate-from-clover"

    def _make_root(self, tmp):
        root = tmp / "root"
        for d in ("etc/apt/sources.list.d", "etc/xdg", "etc/skel/.config", "etc/init.d",
                  "usr/lib", "usr/share/keyrings", "usr/share/color-schemes", "home/tester",
                  "var/backups/wolf-fi"):
            (root / d).mkdir(parents=True, exist_ok=True)
        (root / "etc" / "os-release").write_text(
            'ID=clover\nNAME="Clover"\nPRETTY_NAME="Clover"\n')
        (root / "usr" / "lib" / "os-release").write_text(
            'ID=clover\nNAME="Clover"\nPRETTY_NAME="Clover"\n')
        (root / "etc" / "kdeglobals").write_text("[General]\nColorScheme=WolfFiFluent\n")
        (root / "etc" / "apt" / "sources.list.d" / "clover.list").write_text(
            "deb https://clover-devel.github.io/clover/debian excalibur main\n")
        (root / "etc" / "wolf-fi" / "test-repo-key").parent.mkdir(parents=True, exist_ok=True)
        (root / "etc" / "wolf-fi" / "test-repo-key").write_text("FAKE-KEY\n")
        return root

    def _env(self, root, pkgs_file):
        env = dict(os.environ)
        env.update({
            "WOLF_FI_LANG": "en",
            "WOLF_FI_ROOT": str(root),
            "WOLF_FI_BACKUP_DIR": str(root / "var" / "backups" / "wolf-fi"),
            "WOLF_FI_TEST_NO_APT": "1",
            "WOLF_FI_TEST_NO_LOOK": "1",
            "WOLF_FI_TEST_NO_GRUB": "1",
            "WOLF_FI_TEST_CLOVER_PKGS_FILE": str(pkgs_file),
            "WOLF_FI_TARGET_USER": "tester",
        })
        return env

    def test_check_dry_run_migrate_and_rollback(self):
        with tempfile.TemporaryDirectory() as tmpd:
            tmp = Path(tmpd)
            root = self._make_root(tmp)
            pkgs = tmp / "clover.pkgs"
            pkgs.write_text("clover-desktop clover-magic\n")
            env = self._env(root, pkgs)

            proc = subprocess.run(["/bin/bash", str(self.SCRIPT), "--check"], env=env,
                                  capture_output=True, text=True, check=False)
            self.assertEqual(proc.returncode, 0, proc.stderr)
            self.assertIn("Clover detected: yes", proc.stdout)
            self.assertIn("Clover packages installed: 2", proc.stdout)

            proc = subprocess.run(["/bin/bash", str(self.SCRIPT), "--dry-run"], env=env,
                                  capture_output=True, text=True, check=False)
            self.assertEqual(proc.returncode, 0, proc.stderr)
            self.assertIn("apt-get purge", proc.stdout)
            # A dry run must not change anything.
            self.assertIn("ID=clover", (root / "etc" / "os-release").read_text())

            proc = subprocess.run(["/bin/bash", str(self.SCRIPT)], env=env,
                                  capture_output=True, text=True, check=False)
            self.assertEqual(proc.returncode, 0, proc.stdout + proc.stderr)
            self.assertIn("Migration checks: all OK", proc.stdout)
            self.assertIn("ID=wolf-fi", (root / "etc" / "os-release").read_text())
            self.assertFalse((root / "etc" / "apt" / "sources.list.d" / "clover.list").exists())
            repo = root / "etc" / "apt" / "sources.list.d" / "wolf-fi.list"
            self.assertTrue(repo.exists())
            self.assertIn("wolf-fi-os-maintainers.github.io/wolf-fi/debian", repo.read_text())
            self.assertEqual((root / "usr" / "share" / "keyrings" / "wolf-fi-archive-keyring.gpg").read_text().strip(), "FAKE-KEY")
            backups = list((root / "var" / "backups" / "wolf-fi").glob("wolf-fi-clover-etc-*.tar.gz"))
            self.assertTrue(backups, "no /etc backup created")
            manifests = list((root / "var" / "backups" / "wolf-fi").glob("wolf-fi-clover-etc-*.packages"))
            self.assertTrue(manifests, "no package manifest created")
            manifest = manifests[0].read_text()
            self.assertIn("edition=", manifest)
            self.assertIn("backup_file=", manifest)
            self.assertIn("old-clover=clover-desktop", manifest)
            self.assertIn("clover-magic", manifest)
            self.assertIn("new-wolf-fi=", manifest)

            proc = subprocess.run(["/bin/bash", str(self.SCRIPT), "--verify"], env=env,
                                  capture_output=True, text=True, check=False)
            self.assertEqual(proc.returncode, 0, proc.stdout + proc.stderr)

            proc = subprocess.run(["/bin/bash", str(self.SCRIPT), "--rollback", str(backups[0])],
                                  env=env, capture_output=True, text=True, check=False)
            self.assertEqual(proc.returncode, 0, proc.stdout + proc.stderr)
            self.assertIn("ID=clover", (root / "etc" / "os-release").read_text())
            self.assertTrue((root / "etc" / "apt" / "sources.list.d" / "clover.list").exists())

    def test_clover_launcher_wrapper_execs_the_migration(self):
        migrate = (REPO_ROOT / "packaging" / "wolf-fi-magic" / "usr" / "local" / "bin" / "wolf-fi-migrate").read_text()
        self.assertIn("wolf-fi-migrate-from-clover", migrate)
        guard = (REPO_ROOT / "packaging" / "wolf-fi-apt-guard" / "usr" / "lib" / "wolf-fi" / "apt-guard").read_text()
        self.assertIn("clover|clover-*)", guard)


class PopExtendedDarkIconsTests(unittest.TestCase):
    """The dark icon theme must resolve the panel icons to light or currentColor art."""

    THEME_PATH = (REPO_ROOT / "packaging" / "wolf-fi-base-config" / "usr" / "share"
                  / "icons" / "Pop-Extended-dark" / "index.theme")
    ICONS_ROOT = Path("/usr/share/icons")
    PANEL_ICONS = {
        "klipper": "klipper-symbolic",
        "org.kde.plasma.clipboard": "org.kde.plasma.clipboard",
        "kdeconnect": "kdeconnect-symbolic",
        "preferences-system-power": "preferences-system-power-symbolic",
        "org.kde.plasma.battery": "org.kde.plasma.battery",
        "org.kde.plasma.bluetooth": "org.kde.plasma.bluetooth",
        "preferences-system-bluetooth-symbolic": "preferences-system-bluetooth-symbolic",
    }

    def _inherits(self, theme):
        index = self.ICONS_ROOT / theme / "index.theme"
        if theme == "Pop-Extended-dark":
            index = self.THEME_PATH
        if not index.is_file():
            return []
        for line in index.read_text(errors="ignore").splitlines():
            if line.startswith("Inherits="):
                return [name.strip() for name in line.split("=", 1)[1].split(",") if name.strip()]
        return []

    def _chain(self):
        seen, todo = [], ["Pop-Extended-dark"]
        while todo:
            theme = todo.pop(0)
            if theme in seen or not (self.ICONS_ROOT / theme).is_dir():
                continue
            seen.append(theme)
            todo.extend(self._inherits(theme))
        return seen

    def _lookup(self, name):
        """Follow the theme chain like the icon loader: each theme, then its dirs."""
        for theme in self._chain():
            for ext in (".svg", ".svgz", ".png"):
                candidate = self.ICONS_ROOT / theme / "symbolic" / "apps" / (name + ext)
                if candidate.exists():
                    return candidate
            for size in ("16", "22", "24", "32", "48", "64", "symbolic"):
                for sub in ("apps", "actions", "devices", "status", "preferences"):
                    candidate = self.ICONS_ROOT / theme / size / sub / (name + ".svg")
                    if candidate.exists():
                        return candidate
        return None

    def test_dark_theme_inherits_dark_breeze_before_light_papirus(self):
        inherits = self._inherits("Pop-Extended-dark")
        self.assertEqual(inherits, ["Pop-Extended", "breeze-dark", "Pop", "Papirus", "hicolor"])
        self.assertLess(inherits.index("breeze-dark"), inherits.index("Papirus"))

    def test_panel_icons_resolve_to_light_or_current_color(self):
        if not (self.ICONS_ROOT / "breeze-dark").is_dir() or not (self.ICONS_ROOT / "Papirus").is_dir():
            self.skipTest("/usr/share/icons themes not installed on this machine")
        for plain, expected in self.PANEL_ICONS.items():
            with self.subTest(icon=plain):
                path = self._lookup(expected)
                self.assertIsNotNone(path, f"{expected} not found in the Pop-Extended-dark chain")
                text = path.read_text(errors="ignore")
                light_or_current = ("currentColor" in text
                                    or "#f2f2f2" in text or "#fcfcfc" in text or "#ffffff" in text)
                self.assertTrue(light_or_current,
                                f"{expected} resolved to {path} which uses dark colours")
                self.assertNotIn("Papirus", path.parts,
                                 f"{expected} resolved to the light Papirus theme: {path}")


if __name__ == "__main__":
    unittest.main()
