#!/usr/bin/env python3
import bz2, gzip, hashlib, html, re, shutil, subprocess, sys
from pathlib import Path

root = Path(__file__).resolve().parents[1]
out = Path(sys.argv[1] if len(sys.argv) == 2 else root / "_site").resolve()
if out.exists() and any(out.iterdir()):
    raise SystemExit(f"Choose an empty output folder: {out}")
(out / "debs").mkdir(parents=True, exist_ok=True)
arch = "iphoneos-arm64"
entries = []
seen = set()
for deb in sorted((root / "debs").glob("*.deb")):
    if deb.is_symlink() or not re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9_.+~-]*\.deb", deb.name):
        raise SystemExit(f"Unsafe package filename: {deb.name}")
    ctl = subprocess.check_output(["dpkg-deb", "--field", str(deb)], text=True).strip("\n")
    fields = {}
    lines = []
    keep = False
    for line in ctl.splitlines():
        if line.startswith((" ", "\t")):
            if keep:
                lines.append(line)
            continue
        key, sep, value = line.partition(":")
        if not sep or not re.fullmatch(r"[A-Za-z0-9-]+", key):
            raise SystemExit(f"Invalid control field in {deb.name}")
        key = key.lower()
        if key in fields:
            raise SystemExit(f"Duplicate control field in {deb.name}: {key}")
        fields[key] = value.strip()
        keep = key not in {"filename","size","md5sum","sha1","sha256","sha512"}
        if keep:
            lines.append(line)
    if fields.get("architecture") not in {arch, "all"}:
        raise SystemExit(f"{deb.name}: expected rootless {arch} or all")
    if not all(fields.get(k) for k in ("package","version","description")):
        raise SystemExit(f"{deb.name}: missing required package metadata")
    ident = (fields["package"], fields["version"], fields["architecture"])
    if ident in seen:
        raise SystemExit(f"Duplicate package/version/architecture: {ident}")
    seen.add(ident)
    subprocess.run(["dpkg", "--validate-version", fields["version"]], check=True)
    subprocess.run(["dpkg", "--validate-pkgname", fields["package"]], check=True)
    # Public test release metadata lives in the repository; preserve the verified DEB bytes.
    if ident[:2] == ("com.e8sihle.waliquid", "10.0.0~rc9"):
        base = "https://e8sihle-collab.github.io/repo/"
        lines = [s for s in lines if s.partition(":")[0].lower() not in {"icon", "homepage", "depiction", "sileodepiction", "description"}]
        lines.extend([
            "Description: Adaptive Liquid Glass for WhatsApp. Free public release candidate; device testing continues.",
            "Icon: " + base + "e8WALiquid-icon.png",
            "Homepage: " + base + "e8WALiquid.html",
            "Depiction: " + base + "e8WALiquid.html",
            "SileoDepiction: " + base + "e8WALiquid.json",
        ])
    if ident[:2] == ("com.ehgpt.fix", "0.4.0~beta2"):
        base = "https://e8sihle-collab.github.io/repo/"
        lines = [s for s in lines if s.partition(":")[0].lower() not in {"icon", "homepage", "depiction", "sileodepiction", "description"}]
        lines.extend([
            "Description: Unofficial legacy ChatGPT diagnostics and opt-in experimental exact-build crash recovery. Free beta; device testing pending.",
            "Icon: " + base + "e8GPTFix-icon.png",
            "Homepage: " + base + "e8GPTFix.html",
            "Depiction: " + base + "e8GPTFix.html",
            "SileoDepiction: " + base + "e8GPTFix.json",
        ])
    if ident[:2] == ("com.user.btmicrouter", "2.1.1"):
        base = "https://e8sihle-collab.github.io/repo/"
        lines = [s for s in lines if s.partition(":")[0].lower() not in {"icon", "homepage", "depiction", "sileodepiction", "description"}]
        lines.extend([
            "Description: Keep AirPods or Bluetooth audio connected while using the iPhone microphone for potentially clearer speech. Read the security notes before installing.",
            "Icon: " + base + "BTMicRouter-icon.png",
            "Homepage: " + base + "BTMicRouter.html",
            "Depiction: " + base + "BTMicRouter.html",
            "SileoDepiction: " + base + "BTMicRouter.json",
        ])
    if ident[:2] == ("com.e8.connect", "1.3.1"):
        base = "https://e8sihle-collab.github.io/repo/"
        # Replace the full multiline description, including its continuation lines.
        drop = {"icon", "homepage", "depiction", "sileodepiction", "description"}
        filtered = []
        for line in lines:
            if not line.startswith((" ", "\t")):
                keep = line.partition(":")[0].lower() not in drop
            if keep:
                filtered.append(line)
        lines = filtered + [
            "Description: See your earbuds’ battery as soon as they connect. Add the case on supported models.",
            "Icon: " + base + "e8Connect-icon.png",
            "Homepage: " + base + "e8Connect.html",
            "Depiction: " + base + "e8Connect.html",
            "SileoDepiction: " + base + "e8Connect.json",
        ]
    data = deb.read_bytes()
    rel = "debs/" + deb.name
    (out / rel).write_bytes(data)
    lines.extend([f"Filename: ./{rel}", f"Size: {len(data)}",
                  f"MD5sum: {hashlib.md5(data).hexdigest()}",
                  f"SHA256: {hashlib.sha256(data).hexdigest()}"])
    entries.append(("\n".join(lines), fields, rel))

packages = "".join(row[0]+"\n\n" for row in entries).encode()
indexes = {"Packages":packages, "Packages.gz":gzip.compress(packages, mtime=0),
           "Packages.bz2":bz2.compress(packages)}
for name, data in indexes.items():
    (out / name).write_bytes(data)
release = ("Origin: e8 Tweaks\nLabel: e8 Tweaks\nSuite: stable\n"
           "Version: 1.0\nArchitectures: iphoneos-arm64\n"
           "Components: main\nDescription: Rootless iOS tweaks by e8\n")
for label, algo in (("MD5Sum", "md5"), ("SHA256", "sha256")):
    release += label+":\n"
    for name, data in indexes.items():
        release += f" {hashlib.new(algo,data).hexdigest()} {len(data)} {name}\n"
(out / "Release").write_text(release, encoding="utf-8")
cards = "\n".join(f'<li><a href="https://github.com/e8sihle-collab/repo/releases/download/public-debs/{html.escape(Path(rel).name,quote=True)}">{html.escape(meta.get("name") or meta["package"])}</a> <span>{html.escape(meta["version"])}</span> <a href="{html.escape(rel,quote=True)}" aria-label="Direct download, uncounted">Direct</a></li>' for _,meta,rel in entries)
page = (root / "landing.html").read_text(encoding="utf-8").replace("<!-- PACKAGE_LIST -->",cards or "<li>No packages published yet.</li>")
(out / "index.html").write_text(page, encoding="utf-8")
# Place the source icons alongside Release and Packages for Sileo.
for icon in ("CydiaIcon.png", "CydiaIcon@2x.png", "CydiaIcon@3x.png"):
    asset = root / icon
    if asset.is_file():
        shutil.copyfile(asset, out / icon)
# Explicit allowlist: never copy private source, installers or logs into Pages.
for name in ("downloads.html", "e8WALiquid.html", "e8WALiquid.json", "e8WALiquid-icon.png", "e8WALiquid-10.0.0-rc9-universal.dylib", "after-hours-story.jpg", "e8GPTFix.html", "e8GPTFix.json", "e8GPTFix-icon.png", "BTMicRouter.html", "BTMicRouter.json", "BTMicRouter-icon.png", "e8Connect.html", "e8Connect.json", "e8Connect-icon.png", "e8Connect-audio.png"):
    asset = root / name
    if asset.is_file():
        shutil.copyfile(asset, out / name)
(out / ".nojekyll").touch()
print(f"Indexed {len(entries)} packages in {out}")

