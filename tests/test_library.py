import unittest
from pathlib import Path

from lupa.lua51 import LuaRuntime

ROOT = Path(__file__).resolve().parents[1]
MODULES = ROOT / "apocalipsebr_bplib/common/media/lua/shared"
FIXTURES = ROOT / "tests/lua"


class LibraryTests(unittest.TestCase):
    def run_fixture(self, name):
        lua = LuaRuntime(encoding=None, register_eval=False, register_builtins=False)
        lua.execute(b'debug.sethook(function() error("fixture instruction budget exhausted") end, "", 5000000)')
        lua.execute((FIXTURES / "harness.lua").read_bytes(), name=b"harness.lua")
        loaded = {}

        def require(module):
            if module not in loaded:
                path = MODULES / (module.decode() + ".lua")
                loaded[module] = lua.execute(path.read_bytes(), name=module)
            return loaded[module]

        lua.globals().require = require
        lua.execute((FIXTURES / name).read_bytes(), name=name.encode())

    def test_jobs_and_clock(self):
        self.run_fixture("jobs.lua")

    def test_coalescing(self):
        self.run_fixture("coalesce.lua")

    def test_commands(self):
        self.run_fixture("commands.lua")

    def test_per_mod_lanes(self):
        self.run_fixture("lanes.lua")


    def test_debug_tools(self):
        self.run_fixture("debug-tools.lua")

    def test_dispatch_logs(self):
        self.run_fixture("dispatch-logs.lua")


if __name__ == "__main__":
    unittest.main()
