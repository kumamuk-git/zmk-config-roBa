"""Build one build.yaml entry or the entire matrix in an isolated west workspace."""
import argparse
import shlex
import shutil
import subprocess
from pathlib import Path

import yaml

ROOT = Path(__file__).resolve().parents[1]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("workspace", type=Path, help="New directory outside the checkout")
    parser.add_argument("--shield", help="Only build this shield")
    args = parser.parse_args()
    targets = yaml.safe_load((ROOT / "build.yaml").read_text())["include"]
    if args.shield:
        targets = [t for t in targets if t["shield"] == args.shield]
        if not targets:
            parser.error(f"Unknown shield: {args.shield}")

    work = args.workspace.resolve()
    work.mkdir(parents=True, exist_ok=False)
    shutil.copytree(ROOT / "config", work / "config")

    def run(*cmd):
        subprocess.run(cmd, check=True, cwd=work)

    run("west", "init", "-l", "config")
    run("west", "update", "--fetch-opt=--filter=tree:0")
    projects = yaml.safe_load((work / "config/west.yml").read_text())["manifest"]["projects"]
    run("west", "list", "-f", "{name} {url} {abspath} {sha}",
        *(p["name"] for p in projects), "zephyr")
    run("west", "manifest", "--freeze", "--active-only", "-o", "frozen.yml")
    run("bash", ROOT / "scripts/apply-patches.sh")
    run("west", "zephyr-export")
    zmk = subprocess.check_output(["west", "list", "-f", "{abspath}", "zmk"],
                                  cwd=work, text=True).strip()
    artifacts = work / "firmware"
    artifacts.mkdir()
    for target in targets:
        shield = target["shield"]
        build = work / "build" / shield
        snippet = ["-S", target["snippet"]] if target.get("snippet") else []
        run("west", "build", "-s", Path(zmk) / "app", "-d", build, "-b", target["board"],
            *snippet, "--", f"-DSHIELD={shield}", f"-DZMK_CONFIG={work / 'config'}",
            f"-DZMK_EXTRA_MODULES={ROOT}", *shlex.split(target.get("cmake-args", "")))
        uf2 = build / "zephyr/zmk.uf2"
        if not uf2.stat().st_size:
            raise RuntimeError(f"Empty UF2 for {shield}")
        shutil.copyfile(uf2, artifacts / (target["artifact-name"] + ".uf2"))


if __name__ == "__main__":
    main()
