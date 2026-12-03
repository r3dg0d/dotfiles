"""Admin update entry point, called by a store-owned wrapper with fixed deployment paths."""
import fcntl
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import stat
import subprocess
import sys
import tempfile
from urllib.request import urlopen


def next_release(current):
    year, month = current.split(".")
    if month == "05":
        return f"{year}.11"
    if month == "11":
        return f"{int(year) + 1:02d}.05"
    raise ValueError("Unknown stable release series")


def release_source(source, target, revision):
    if not re.fullmatch(r"\d{2}\.(05|11)", target) or not re.fullmatch(r"[a-f0-9]{40}", revision):
        raise ValueError("Invalid stable release or revision")
    rules = (
        (r'(?m)^([ \t]*nixpkgs\.url\s*=\s*)"github:NixOS/nixpkgs/[^"\n]+"',
         f"github:NixOS/nixpkgs/{revision}"),
        (r'(?m)^([ \t]*url\s*=\s*)"github:nix-community/home-manager/release-\d{2}\.\d{2}"',
         f"github:nix-community/home-manager/release-{target}"),
    )
    for pattern, url in rules:
        source, count = re.subn(pattern, lambda match: f'{match[1]}"{url}"', source)
        if count != 1:
            raise ValueError("Unsupported configuration layout for a stable release upgrade")
    return source


def trusted(path):
    for part in (path, *path.parents):
        info = part.lstat()
        if info.st_uid != 0 or info.st_mode & 0o022 or stat.S_ISLNK(info.st_mode):
            raise ValueError("Expected an administrator-owned configuration path")


def atomic(path, data):
    with tempfile.NamedTemporaryFile(dir=path.parent, delete=False) as output:
        output.write(data)
        name = output.name
    os.chmod(name, 0o644)
    os.replace(name, path)


def call(log, *args):
    subprocess.run(args, stdin=subprocess.DEVNULL, stdout=log, stderr=log, check=True)


def stage_system(log, flake, host, nix, nix_env, release, revision, expected_lock):
    if not re.fullmatch(r"[A-Za-z0-9_-]+", host):
        raise ValueError("Invalid NixOS output")
    for path in (flake, flake / "flake.nix", flake / "flake.lock"):
        trusted(path)
    live_source, live_lock = flake / "flake.nix", flake / "flake.lock"
    source, lock = live_source.read_bytes(), live_lock.read_bytes()
    if hashlib.sha256(lock).hexdigest() != expected_lock:
        raise ValueError("The flake lock changed. Check again before applying updates.")
    profile = Path("/nix/var/nix/profiles/system")
    previous = profile.resolve(strict=True)
    with tempfile.TemporaryDirectory(prefix=".update-glass-", dir=flake.parent) as directory:
        work = Path(directory)
        candidate = work / "configuration"
        shutil.copytree(flake, candidate, symlinks=True, ignore=shutil.ignore_patterns("result", ".git"))
        inputs = json.loads(lock)
        nodes = inputs["nodes"]
        floating = [name for name, key in nodes[inputs["root"]]["inputs"].items()
                    if isinstance(key, str) and re.fullmatch(r"[A-Za-z0-9_-]+", name)
                    and not nodes[key].get("original", {}).get("rev")
                    and nodes[key].get("original", {}).get("type") != "path"]
        if release:
            baseline = re.match(r"\d{2}\.\d{2}", (previous / "nixos-version").read_text())
            if not baseline or release != next_release(baseline[0]):
                raise ValueError("Only an upgrade to the next stable series can be staged")
            with urlopen(f"https://channels.nixos.org/nixos-{release}/git-revision", timeout=20) as remote:
                published = remote.read(200).decode().strip()
            if published != revision:
                raise ValueError("The published stable revision changed. Check again before applying updates.")
            (candidate / "flake.nix").write_text(release_source(source.decode(), release, revision))
            floating.extend(("nixpkgs", "home-manager"))
        if floating:
            call(log, nix, "flake", "update", "--flake", f"path:{candidate}", "--", *sorted(set(floating)))
        built = work / "built"
        try:
            call(log, nix, "build", "--no-write-lock-file", "--out-link", str(built),
                 f"path:{candidate}#nixosConfigurations.{host}.config.system.build.toplevel")
        except subprocess.CalledProcessError as error:
            raise ValueError("Candidate system build failed") from error
        closure = built.resolve(strict=True)
        if not re.fullmatch(r"/nix/store/[a-z0-9]{32}-nixos-system-[A-Za-z0-9._+-]+", str(closure)):
            raise ValueError("The build did not return a NixOS system closure")
        if live_source.read_bytes() != source or live_lock.read_bytes() != lock or profile.resolve() != previous:
            raise ValueError("The configuration or system profile changed during the build")
        backup = Path(log.name).with_suffix("")
        backup.mkdir(mode=0o700)
        (backup / "flake.nix").write_bytes(source)
        (backup / "flake.lock").write_bytes(lock)
        (backup / "previous-system").write_text(str(previous) + "\n")
        call(log, nix_env, "--profile", str(profile), "--set", str(closure))
        try:
            call(log, str(closure / "bin/switch-to-configuration"), "boot")
            atomic(live_source, (candidate / "flake.nix").read_bytes())
            atomic(live_lock, (candidate / "flake.lock").read_bytes())
        except (OSError, subprocess.CalledProcessError):
            atomic(live_source, source)
            atomic(live_lock, lock)
            call(log, nix_env, "--profile", str(profile), "--set", str(previous))
            call(log, str(previous / "bin/switch-to-configuration"), "boot")
            raise


def install_firmware(log, fwupd, digest):
    result = subprocess.run([fwupd, "get-updates", "--json"], capture_output=True, text=True, check=False)
    if result.returncode not in (0, 2):
        print(result.stderr, file=log)
        raise ValueError("Could not verify firmware availability")
    data = json.loads(result.stdout) if result.stdout.strip() else {}
    selected = sorted((device.get("DeviceId", ""), release.get("Version", ""))
                      for device in data.get("Devices", []) for release in device.get("Releases", []))
    actual = hashlib.sha256(json.dumps(selected).encode()).hexdigest()
    if not selected or actual != digest:
        raise ValueError("Available firmware changed. Check again before applying updates.")
    call(log, fwupd, "update", "--assume-yes", "--no-reboot-check")


def main(args):
    if os.geteuid() != 0:
        raise PermissionError("Administrator authentication is required")
    flake, host, nix, nix_env, fwupd, action, *options = args
    os.umask(0o077)
    state = Path("/var/lib/nixos-update-glass")
    state.mkdir(mode=0o700, exist_ok=True)
    trusted(state)
    with (state / "operation.lock").open("a") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        with tempfile.NamedTemporaryFile(mode="w", dir=state,
                                         prefix=action if action in ("system", "firmware") else "invalid",
                                         suffix=".log", delete=False) as log:
            try:
                if action == "firmware" and len(options) == 1:
                    install_firmware(log, fwupd, options[0])
                elif action == "system" and len(options) == 3:
                    stage_system(log, Path(flake), host, nix, nix_env, *options)
                else:
                    raise ValueError("Invalid administrator update request")
            except Exception:
                print(f"Administrator update failed. Log: {log.name}", file=sys.stderr)
                raise


if __name__ == "__main__":
    try:
        main(sys.argv[1:])
    except (ValueError, OSError, subprocess.CalledProcessError) as exc:
        print(str(exc), file=sys.stderr)
        sys.exit(1)
