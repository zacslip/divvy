"""Copy the addon into WoW Forever's AddOns folder, after the offline tests pass.

    python tools/install.py

Then /reload in game (a full restart the first time, or when a file was added). Only our own folder
inside AddOns is ever touched.

Where WoW Forever is (its _forever_ folder), first that's set:
    the WOW_FOREVER environment variable
    tools/wow_path.txt (one line; not in git, so each PC keeps its own)
    the Battle.net default, C:\\Program Files (x86)\\World of Warcraft\\_forever_
"""
import os
import shutil
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
NAME = "YNMLootTracker"
DEFAULT = r"C:\Program Files (x86)\World of Warcraft\_forever_"


def wow_folder():
    if os.environ.get("WOW_FOREVER"):
        return os.environ["WOW_FOREVER"]
    local = os.path.join(ROOT, "tools", "wow_path.txt")
    if os.path.isfile(local):
        with open(local, encoding="utf-8") as f:
            line = f.read().strip()
        if line:
            return line
    return DEFAULT


def main():
    if subprocess.run([sys.executable, os.path.join(ROOT, "tests", "run.py")]).returncode != 0:
        sys.exit("Tests failed: not installing.")
    addons = os.path.join(wow_folder(), "Interface", "AddOns")
    if not os.path.isdir(addons):
        sys.exit(f"WoW Forever AddOns folder not found: {addons}\nSet WOW_FOREVER to the _forever_ folder.")
    target = os.path.join(addons, NAME)
    if os.path.isdir(target):
        shutil.rmtree(target)
    shutil.copytree(os.path.join(ROOT, NAME), target)
    print(f"Installed {NAME} -> {target}")


if __name__ == "__main__":
    main()
