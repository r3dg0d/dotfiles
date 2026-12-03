import argparse
import fcntl
import hashlib
from concurrent.futures import ThreadPoolExecutor
from datetime import date, datetime
import json
import os
from pathlib import Path
import re
import subprocess
import tempfile
from urllib.error import HTTPError
from urllib.request import urlopen


def run(*args, timeout=50, accepted=(0,)):
    proc = subprocess.run(args, text=True, capture_output=True, timeout=timeout)
    if proc.returncode not in accepted:
        # Provider diagnostics can contain private remote URLs and credentials.
        if args[:3] == ("nix", "profile", "upgrade") and "There is a conflict" in proc.stderr:
            raise RuntimeError("Profile file conflict. Resolve duplicate packages or their priorities.")
        raise RuntimeError(f"{args[0]} returned exit code {proc.returncode}")
    return proc.stdout


def row(name, state, detail, changes=()):
    return dict(name=name, state=state, detail=detail, changes=list(changes))


def probe(name, check):
    try:
        return check()
    except (OSError, ValueError, KeyError, TypeError, RuntimeError, subprocess.TimeoutExpired) as exc:
        detail = str(exc) if isinstance(exc, (RuntimeError, subprocess.TimeoutExpired)) else type(exc).__name__
        if isinstance(exc, subprocess.TimeoutExpired):
            detail = "Check timed out"
        return [row(name, "Unavailable", detail)]


def flatpak(scope):
    raw = run("flatpak", "remote-ls", f"--{scope}", "--updates",
              "--columns=application,branch,version")
    changes = [" · ".join(line.split("\t")) for line in raw.splitlines() if line.strip()]
    return [row(f"Flatpak · {scope}", "Available" if changes else "Current",
                f"{len(changes)} updates", changes)]


def firmware_digest(data):
    selected = sorted((device.get("DeviceId", ""), release.get("Version", ""))
                      for device in data.get("Devices", []) for release in device.get("Releases", []))
    return hashlib.sha256(json.dumps(selected).encode()).hexdigest()


def firmware():
    raw = run("fwupdmgr", "get-updates", "--json", accepted=(0, 2))
    data = json.loads(raw) if raw.strip() else {}
    changes = [f"{device.get('Name', 'Device')} → {release.get('Version', 'unknown')}"
               for device in data.get("Devices", []) for release in device.get("Releases", [])]
    return [dict(row("Firmware", "Available" if changes else "Current",
                "fwupd metadata", changes), digest=firmware_digest(data))]


def release():
    running = run("nixos-version")
    boot_profile = Path("/nix/var/nix/profiles/system/nixos-version")
    installed = re.match(r"(\d+\.\d+)", boot_profile.read_text() if boot_profile.is_file() else running)
    if not installed:
        raise ValueError("Unrecognized NixOS release")
    today = date.today()
    train = (today.year, 11) if today.month >= 11 else (today.year, 5) if today.month >= 5 else (today.year - 1, 11)
    for year, month in (train, (train[0], 5) if train[1] == 11 else (train[0] - 1, 11)):
        candidate = f"{year % 100:02d}.{month:02d}"
        try:
            with urlopen(f"https://channels.nixos.org/nixos-{candidate}/git-revision", timeout=12) as reply:
                revision = reply.read(200).decode().strip()
            if not re.fullmatch("[0-9a-f]{40}", revision):
                raise RuntimeError("Invalid channel response")
        except HTTPError as exc:
            if exc.code == 404:
                continue
            raise
        changes = [f"{installed[1]} → {candidate}"] if candidate > installed[1] else []
        return [dict(row("NixOS release", "Available" if changes else "Current",
                    "Stable release · stages for next boot", changes), release=candidate, revision=revision)]
    raise RuntimeError("No recent stable channel responded")


def overlapping_commands(entries, name):
    entry = entries[name]
    if not entry.get("active", True):
        return []
    def bin_names(data):
        return {command.name for path in data.get("storePaths", [])
                for command in (Path(path) / "bin").glob("*")}
    names = bin_names(entry)
    return sorted(other for other, data in entries.items()
                  if other != name and data.get("active", True)
                  and data.get("priority") == entry.get("priority")
                  and names & bin_names(data))


def profile():
    entries = json.loads(run("nix", "profile", "list", "--json")).get("elements", {})
    def check(entry):
        name, data = entry
        source, attr = data.get("originalUrl"), data.get("attrPath")
        paths = data.get("storePaths", [])
        if not source or not attr or not paths:
            return name, None, None
        # Resolve the existing package attribute against its original source.
        candidate = run("nix", "eval", "--raw", "--no-write-lock-file", "--",
                        f"{source.split('#', 1)[0]}#{attr}.version", timeout=30)
        installed = re.search(r"(?<=-)([0-9][^/]*?)(?:-(?:bin|lib|dev|out|man))?$",
                              Path(paths[0]).name.split("-", 1)[-1])
        return name, installed[1] if installed else None, candidate

    def safe(entry):
        try:
            return check(entry)
        except (OSError, RuntimeError, subprocess.TimeoutExpired):
            return entry[0], None, None

    with ThreadPoolExecutor(max_workers=4) as pool:
        results = list(pool.map(safe, entries.items()))
    changes = [f"{name}: {old} → {new}" for name, old, new in results if old and new and old != new]
    unknown = sum(not old or not new for _, old, new in results)
    comparable = [(name, old, new) for name, old, new in results if old and new and old != new]
    newer, older = [], set()
    if comparable:
        with tempfile.TemporaryDirectory(dir="/tmp") as directory:
            source = Path(directory) / "versions.json"
            source.write_text(json.dumps([[old, new] for _, old, new in comparable]))
            comparison = json.loads(run("nix", "eval", "--impure", "--json", "--expr",
                "map (p: builtins.compareVersions (builtins.elemAt p 0) (builtins.elemAt p 1))"
                f" (builtins.fromJSON (builtins.readFile {source}))"))
        newer = [name for (name, _, _), direction in zip(comparable, comparison)
                 if direction < 0 and re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9_.+-]*", name)]
        older = {name for (name, _, _), direction in zip(comparable, comparison) if direction > 0}
    changes = [item + (" · older candidate skipped" if item.split(":", 1)[0] in older else "") for item in changes]
    blocked = {name: overlapping_commands(entries, name) for name in newer}
    safe = [name for name in newer if not blocked[name]]
    details = [f"{name}: shares commands at the same priority with {', '.join(peers)}"
               for name, peers in blocked.items() if peers]
    summary = f"{len(safe)} ready · {len(older)} older skipped · {len(details)} conflicts · {unknown} unknown"
    result = row("Nix profile", "Available" if safe else "Review" if changes or unknown else "Current",
                 summary, details + changes)
    newer = safe
    result["targets"] = newer
    return [result]


FACTS = r'''
cfg: let
  entries = ps: builtins.sort builtins.lessThan (builtins.map (p:
    if p ? pname && p ? version then p.pname + " " + p.version
    else p.name or "(unnamed)") ps);
in {
  kernel = cfg.boot.kernelPackages.kernel.version;
  nvidia = if builtins.elem "nvidia" cfg.services.xserver.videoDrivers
    then cfg.hardware.nvidia.package.version else null;
  system = entries cfg.environment.systemPackages;
  user = builtins.mapAttrs (_: u: entries u.packages) cfg.users.users;
  home = builtins.mapAttrs (_: h: entries h.home.packages) (cfg.home-manager.users or {});
}
'''


def facts(path, host, lock=None):
    args = ["nix", "eval", "--json", "--no-write-lock-file"]
    if lock is not None:
        args += ["--reference-lock-file", str(lock)]
    return json.loads(run(*args, "--apply", FACTS,
                          f"path:{path}#nixosConfigurations.{host}.config", timeout=100))


def revisions(lock):
    nodes = lock["nodes"]
    return {name: nodes[ref] for name, ref in nodes[lock["root"]]["inputs"].items()
            if isinstance(ref, str)}


def package_diff(before, after):
    return [*(f"+ {name}" for name in sorted(set(after) - set(before))),
            *(f"− {name}" for name in sorted(set(before) - set(after)))]


def flake(path, host, user):
    live = path / "flake.lock"
    original = live.read_bytes()
    before = revisions(json.loads(original))
    floating = sorted(name for name, node in before.items() if
                      not node.get("original", {}).get("rev") and
                      node.get("original", {}).get("type") != "path")
    with tempfile.TemporaryDirectory() as temp:
        lock = Path(temp) / "candidate.lock"
        lock.write_bytes(original)
        if floating:
            run("nix", "flake", "update", "--flake", f"path:{path}",
                "--output-lock-file", str(lock), "--", *floating, timeout=100)
        after = revisions(json.loads(lock.read_bytes()))
        if live.read_bytes() != original:
            raise RuntimeError("The live lock changed during the check")
        changes = []
        for name in sorted(set(before) | set(after)):
            old = before.get(name, {}).get("locked", {})
            new = after.get(name, {}).get("locked", {})
            if old != new:
                changes.append(f"{name}: {str(old.get('rev', 'unknown'))[:12]} → {str(new.get('rev', 'unknown'))[:12]}")
        results = [row("Flake inputs", "Available" if changes else "Current",
                       f"{len(floating)} floating inputs · fixed and local inputs retained", changes)]
        results[0]["lockDigest"] = hashlib.sha256(original).hexdigest()
        try:
            baseline = facts(path, host)
            candidate = facts(path, host, lock) if changes else baseline
        except (OSError, RuntimeError, ValueError, subprocess.TimeoutExpired):
            return results + [row(name, "Unavailable", "Candidate configuration evaluation failed")
                              for name in ("Linux kernel", "NVIDIA driver", "System packages", "User packages")]
    running = os.uname().release
    driver = probe("NVIDIA", lambda: [run("nvidia-smi", "--query-gpu=driver_version",
                                          "--format=csv,noheader", timeout=5).splitlines()[0]])[0]
    def version(name, field, installed):
        old, new = baseline[field], candidate[field]
        changes = [f"{old} → {new}"] if old != new else []
        return row(name, "Available" if changes else "Current" if new else "Unavailable",
                   f"Running {installed or 'unknown'} · configured {old or 'unknown'}", changes)
    system = package_diff(baseline["system"], candidate["system"])
    users = package_diff(baseline["user"].get(user, []) + baseline["home"].get(user, []),
                         candidate["user"].get(user, []) + candidate["home"].get(user, []))
    return results + [version("Linux kernel", "kernel", running),
                      version("NVIDIA driver", "nvidia", driver if isinstance(driver, str) else None),
                      row("System packages", "Available" if system else "Current", "Declarative package set", system),
                      row("User packages", "Available" if users else "Current", "NixOS and Home Manager user packages", users)]


def flatpak_update(scope):
    if scope == "system":
        command = ["/run/wrappers/bin/sudo", "--askpass", "--", os.environ["NIXOS_UPDATES_FLATPAK"]]
    else:
        command = ["flatpak"]
    try:
        run(*command, "update", f"--{scope}", "--noninteractive", "--assumeyes", timeout=3600)
    except RuntimeError as exc:
        if scope == "system":
            raise RuntimeError("Authorization was cancelled or the system Flatpak update failed.") from exc
        raise
    return [row(f"Flatpak · {scope}", "Completed", "Flatpak update finished")]


def admin(action, *args):
    helper = os.environ["NIXOS_UPDATES_ADMIN"]
    process = subprocess.run(["/run/wrappers/bin/sudo", "--askpass", "--", helper, action, *args],
                             text=True, capture_output=True, check=False)
    name = "NixOS system" if action == "system" else "Firmware"
    if process.returncode:
        logfile = re.search(r"Log: (/var/lib/nixos-update-glass/[a-z0-9_-]+\.log)", process.stderr)
        if "Candidate system build failed" in process.stderr:
            detail = "NixOS build failed. The current boot generation was kept."
        elif logfile:
            detail = "The administrator update could not finish."
        else:
            detail = "Administrator authorization was cancelled or unavailable."
        if logfile:
            detail += " Administrator log: " + logfile[1]
        return [row(name, "Failed", detail)]
    return [row(name, "Completed", "Staged for next boot" if action == "system" else "fwupd finished")]


def bulk(scopes, targets, system=None, firmware_update=False):
    runtime = Path(os.environ["XDG_RUNTIME_DIR"])
    with (runtime / "nixos-update-glass.lock").open("a") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        results = []
        for scope in dict.fromkeys(scopes):
            name = f"Flatpak · {scope}"
            results.extend(probe(name, lambda: flatpak_update(scope)))
        if targets:
            def profiles():
                current = set(profile()[0]["targets"])
                names = sorted(set(targets) & current)
                if not names:
                    return [row("Nix profile", "Skipped", "No reviewed entries still have a newer version")]
                def upgrade(name):
                    run("nix", "profile", "upgrade", "--", name, timeout=3600)
                    return [row(f"Nix profile · {name}", "Completed", "Profile entry upgraded")]
                return [item for name in names for item in probe(f"Nix profile · {name}", lambda: upgrade(name))]
            results.extend(probe("Nix profile", profiles))
        if system:
            results.extend(probe("NixOS system", lambda: admin("system", *system)))
        if firmware_update:
            results.extend(probe("Firmware", lambda: admin("firmware", firmware_update)))
        return results


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("flake", type=Path)
    parser.add_argument("host")
    parser.add_argument("user")
    parser.add_argument("--update", action="store_true")
    parser.add_argument("--scope", choices=("user", "system"), action="append", default=[])
    parser.add_argument("--profile-entry", action="append", default=[])
    parser.add_argument("--system", nargs=3, metavar=("RELEASE", "REVISION", "LOCK_DIGEST"))
    parser.add_argument("--firmware")
    args = parser.parse_args()
    if args.update:
        if not (args.scope or args.profile_entry or args.system or args.firmware):
            parser.error("choose at least one reviewed update")
        print(json.dumps({"operations": probe("Update all", lambda: bulk(args.scope, args.profile_entry, args.system, args.firmware))}))
        return
    checks = [
        ("NixOS system", lambda: flake(args.flake.resolve(), args.host, args.user)),
        ("NixOS release", release), ("Firmware", firmware),
        ("Flatpak · user", lambda: flatpak("user")), ("Flatpak · system", lambda: flatpak("system")),
        ("Nix profile", profile),
    ]
    with ThreadPoolExecutor(max_workers=len(checks)) as pool:
        groups = list(pool.map(lambda item: probe(*item), checks))
    print(json.dumps(dict(timestamp=datetime.now().astimezone().isoformat(),
                          rows=[item for group in groups for item in group])))


if __name__ == "__main__":
    main()
