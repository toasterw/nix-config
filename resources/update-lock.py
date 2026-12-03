#!/usr/bin/env python3
import contextlib
import json
import pathlib
import re
import subprocess
import tarfile
import urllib.request

MIRROR = "https://mirror.cachyos.org/repo/x86_64/cachyos"
NVIDIA_RUN_URL = "https://us.download.nvidia.com/XFree86/Linux-x86_64/{v}/NVIDIA-Linux-x86_64-{v}.run"
LOCK_FILE = pathlib.Path(__file__).resolve().parents[1] / "cachyos.lock"
PACKAGES = (
    "cachyos-eac-signing-key",
    "cachyos-settings",
    "linux-cachyos-eac",
    "linux-cachyos-eac-nvidia-open",
    "systemd-boot-cachyos-signed",
)


def parse_desc(text: str) -> dict[str, list[str]]:
    out: dict[str, list[str]] = {}
    for block in text.split("\n\n"):
        if lines := [ln.strip() for ln in block.splitlines() if ln.strip()]:
            if lines[0].startswith("%") and lines[0].endswith("%"):
                out[lines[0][1:-1]] = lines[1:]
    return out


def prefetch_nvidia_sri(url: str) -> str:
    res = subprocess.run(["nix", "store", "prefetch-file", "--json", url], check=True, stdout=subprocess.PIPE, text=True)
    return json.loads(res.stdout)["hash"]


def main() -> None:
    req = urllib.request.Request(f"{MIRROR}/cachyos.db", headers={"User-Agent": "update-lock/1.0"})
    found: dict[str, dict[str, list[str]]] = {}

    with urllib.request.urlopen(req, timeout=60) as resp, tarfile.open(fileobj=resp, mode="r|*") as tf:
        for member in tf:
            if not (member.isfile() and member.name.endswith("/desc")):
                continue
            if (f := tf.extractfile(member)) is None:
                continue
            desc = parse_desc(f.read().decode())
            if (name := desc.get("NAME", [None])[0]) in PACKAGES:
                found[name] = desc
                if len(found) == len(PACKAGES):
                    break

    if missing := [p for p in PACKAGES if p not in found]:
        raise RuntimeError(f"Missing packages in cachyos.db: {', '.join(missing)}")

    nvidia_ver = next(
        (m.group(1) for d in found["linux-cachyos-eac-nvidia-open"].get("DEPENDS", []) if (m := re.match(r"^nvidia-utils=(?:\d+:)?([^-]+)", d))),
        None,
    )
    if not nvidia_ver:
        raise RuntimeError("Could not determine nvidia-utils version from linux-cachyos-eac-nvidia-open")

    existing: dict = {}
    if LOCK_FILE.is_file():
        with contextlib.suppress(json.JSONDecodeError):
            existing = json.loads(LOCK_FILE.read_text())

    nvidia_url = NVIDIA_RUN_URL.format(v=nvidia_ver)
    prev_nv = existing.get("nvidia", {})
    nvidia_sha = prev_nv["sha256"] if prev_nv.get("version") == nvidia_ver and prev_nv.get("sha256") else prefetch_nvidia_sri(nvidia_url)

    lock = {
        **{
            name: {
                "version": found[name]["VERSION"][0],
                "url": f"{MIRROR}/{found[name]['FILENAME'][0]}",
                "sha256": found[name]["SHA256SUM"][0],
            }
            for name in PACKAGES
        },
        "nvidia": {"version": nvidia_ver, "url": nvidia_url, "sha256": nvidia_sha},
    }

    LOCK_FILE.write_text(json.dumps(lock, indent=2) + "\n")
    for name, pkg in lock.items():
        print(f"{name}: {pkg['version']}")


if __name__ == "__main__":
    main()
