"""Run every tests/test_*.lua in its own fresh Lua 5.1 (through lupa), with tests/wow_stub.lua loaded.

    python tests/run.py               all tests
    python tests/run.py loot group    only tests whose name contains one of the words

Exit code 0 when everything passes. Needs: pip install lupa (no `lua` program).
"""
import glob
import os
import sys

try:
    import lupa.lua51 as lupa
except ImportError:
    sys.exit("lupa with Lua 5.1 is needed: pip install lupa")

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def run(path):
    lua = lupa.LuaRuntime(unpack_returned_tuples=True)

    def list_lua(folder):      # every .lua under folder, with forward slashes
        found = sorted(glob.glob(os.path.join(folder, "**", "*.lua"), recursive=True))
        return lua.table_from([f.replace("\\", "/") for f in found])
    lua.globals().LIST_LUA = list_lua
    try:
        lua.execute('dofile("tests/wow_stub.lua")')
        lua.execute("dofile(...)", path.replace("\\", "/"))
        return int(lua.globals().FAILS or 0)
    except Exception as e:     # a Lua error is a failure of that test file
        print(f"  ERROR {e}", flush=True)
        return 1


def main():
    os.chdir(ROOT)
    words = sys.argv[1:]
    failed = 0
    for f in sorted(glob.glob("tests/test_*.lua")):
        if words and not any(w in os.path.basename(f) for w in words):
            continue
        print(f"== {os.path.basename(f)}", flush=True)
        failed += run(f)
    print("\nALL PASS" if failed == 0 else f"\n{failed} FAILED")
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    main()
