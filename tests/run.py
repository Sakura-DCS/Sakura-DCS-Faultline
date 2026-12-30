"""Run Faultline simulations with isolated Lua 5.1 runtimes."""
import argparse
import json
import os
from pathlib import Path
import subprocess
import tempfile
import zipfile

from lupa.lua51 import LuaRuntime


ROOT = Path(__file__).resolve().parents[1]
SERVICES = ROOT.parents[1] / "services"


def simulate(name, *args, attacker=None):
    lua = LuaRuntime(encoding=None)
    lua.globals().attacker = attacker
    path = Path("tests") / (name + ".lua")
    lua.execute(path.read_bytes(), *args, name="@" + path.as_posix())


def verify_package(path, manifest):
    with zipfile.ZipFile(path) as archive:
        script = archive.read(manifest["script"])
        for entry in ("mission", "options", "warehouses", "l10n/DEFAULT/dictionary",
                      "l10n/DEFAULT/mapResource"):
            LuaRuntime(encoding=None).compile(archive.read(entry), name="@" + entry)
    source = b"".join(Path(name + ".lua").read_bytes() + b"\n"
                      for name in manifest["modules"])
    if not script.endswith(source):
        raise ValueError("Packed script differs from the current manifest or sources")
    for side in (1, 2):
        simulate("free_flight", script, attacker=side)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--source-only", action="store_true")
    mode.add_argument("--miz", type=Path, help="verify a local build instead of running Cargo")
    args = parser.parse_args()
    package = args.miz.resolve() if args.miz else None
    os.chdir(ROOT)
    manifest = json.loads(Path("campaign.json").read_bytes())
    lua = LuaRuntime(encoding=None)
    for path in sorted(ROOT.rglob("*.lua")):
        lua.compile(path.read_bytes(), name="@" + path.relative_to(ROOT).as_posix())
    simulate("slots")
    for side in (1, 2):
        simulate("free_flight", attacker=side)
    simulate("air_ops")
    if args.source_only:
        return
    if package:
        verify_package(package, manifest)
        return
    with tempfile.TemporaryDirectory() as tmp:
        output = Path(tmp) / manifest["filename"]
        subprocess.run(["cargo", "run", "--locked", "--manifest-path",
                        SERVICES / "backend/Cargo.toml", "--bin", "pack", "--",
                        ROOT, SERVICES / "server/config", output], check=True)
        verify_package(output, manifest)


if __name__ == "__main__":
    main()
