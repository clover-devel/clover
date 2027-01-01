"""Focused tests for Firewatch launching and the initmanager status parser."""

import importlib.machinery
import importlib.util
import contextlib
import io
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

sys.dont_write_bytecode = True

REPO_ROOT = Path(__file__).resolve().parents[1]
MAGIC_BIN = REPO_ROOT / "packaging" / "clover-magic" / "usr" / "local" / "bin"


def load_script(name, path):
    loader = importlib.machinery.SourceFileLoader(name, str(path))
    spec = importlib.util.spec_from_loader(name, loader)
    module = importlib.util.module_from_spec(spec)
    loader.exec_module(module)
    return module


firewatch = load_script("firewatch_test", MAGIC_BIN / "clover-rescue")
initmanager = load_script("initmanager_test", MAGIC_BIN / "clover-init-gui")
swap_manager = load_script("swap_manager_test", MAGIC_BIN / "clover-zram")
services = load_script("services_test", MAGIC_BIN / "clover-services")


class FirewatchLaunchTests(unittest.TestCase):
    def test_graphical_tools_launch_directly_without_pkexec(self):
        expected_argv = {
            "gparted": ["/usr/sbin/gparted"],
            "timeshift": ["/usr/bin/timeshift-launcher"],
        }
        for tool_id, argv in expected_argv.items():
            with self.subTest(tool=tool_id), \
                    mock.patch.object(firewatch, "missing_package", return_value=""), \
                    mock.patch.object(firewatch.subprocess, "Popen") as popen:
                self.assertEqual(firewatch.launch_tool(tool_id), (True, "", ""))
                self.assertEqual(popen.call_args.args[0], argv)
                self.assertNotIn("pkexec", firewatch.action_cmd(tool_id))


class InitmanagerStatusTests(unittest.TestCase):
    def test_parses_selected_init_in_english_and_portuguese(self):
        self.assertEqual(
            initmanager.parse_selected_init("Selected on boot: runit (/sbin/runit-init)"),
            "runit",
        )
        self.assertEqual(
            initmanager.parse_selected_init(
                "Escolhido no boot: openrc (OpenRC services on SysVinit PID 1)"
            ),
            "openrc",
        )
        self.assertEqual(
            initmanager.parse_selected_init("Escolhido no boot: sysvinit (/sbin/init)"),
            "sysvinit",
        )

    def test_unknown_status_does_not_claim_sysvinit(self):
        self.assertEqual(initmanager.parse_selected_init("status unavailable"), "unknown")

    def test_openrc_migration_enables_core_services_after_preserving_state(self):
        source = (MAGIC_BIN / "clover-init").read_text(encoding="utf-8")
        helper = source.split("enable_openrc_core_services() {", 1)[1].split(
            "\n}\n", 1
        )[0]
        for service in ("network-manager", "elogind", "dbus"):
            self.assertIn(service, helper)
        self.assertIn('rc-update add "$name" default', helper)
        self.assertIn('if [ ! -x "/etc/init.d/$name" ]; then', helper)
        self.assertGreater(
            source.index("enable_openrc_core_services || exit 1"),
            source.index('restore_service_state "$TARGET" || exit 1'),
        )


class ServiceManagerCommandTests(unittest.TestCase):
    def test_openrc_enable_and_disable_use_rc_update(self):
        with mock.patch.object(services, "selected_service_manager", return_value="openrc"):
            self.assertEqual(services.action_command("enable", "network-manager"),
                             "rc-update add network-manager default")
            self.assertEqual(services.action_command("disable", "network-manager"),
                             "rc-update del network-manager default")

    def test_sysv_service_commands_keep_update_rc_d(self):
        with mock.patch.object(services, "selected_service_manager", return_value="sysvinit"):
            self.assertEqual(services.action_command("enable", "network-manager"),
                             "update-rc.d network-manager defaults")


class SwapModeTests(unittest.TestCase):
    def test_installed_zswap_mode_blocks_live_zram_controls(self):
        with tempfile.TemporaryDirectory() as tmp:
            mode_file = Path(tmp) / "clover-swap"
            mode_file.write_text("MODE=zswap\n", encoding="utf-8")
            with mock.patch.object(swap_manager, "SWAP_MODE_FILE", str(mode_file)):
                self.assertEqual(swap_manager.read_swap_mode(), "zswap")
                with contextlib.redirect_stderr(io.StringIO()):
                    self.assertEqual(swap_manager.run_cli(["enable", "--dry-run"]), 2)


if __name__ == "__main__":
    unittest.main()
