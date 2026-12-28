"""Build an embedded x64 release from a clean copy of the runtime resources."""
import argparse
import re
import shutil
import subprocess
import tempfile
from pathlib import Path
from zipfile import ZIP_DEFLATED, ZipFile

ROOT = Path(__file__).resolve().parents[1]
SUFFIXES = {".uid", ".import", ".tscn", ".scn", ".glb", ".png", ".gd", ".gdshader", ".json", ".tres", ".svg", ".res", ".ttf", ".otf", ".po", ".wav"}

def runtime_files(layout):
    # Large development trees can keep a matching release file list locally.
    if layout.is_file():
        for line in layout.read_text(encoding="utf-8").splitlines():
            item = Path(line)
            if not line or item.is_absolute() or item.drive or ".." in item.parts or item.suffix not in SUFFIXES | {".cfg"}:
                raise ValueError(f"Invalid runtime path: {line}")
            yield item
        return
    for folder in ("scripts", "scenes", "assets", "data"):
        for item in sorted((layout / folder).rglob("*")):
            if (item.is_file() and item.suffix in SUFFIXES
                    and not item.name.startswith(("build_report", "review_runtime", "review_crop_manifest"))
                    and item.name not in ("diag_shots.gd", "diag_shots.gd.uid")):
                yield item.relative_to(layout)
    for name in ("main.tscn", "startrail.svg", "startrail.svg.import", "export_presets.cfg"):
        yield Path(name)

def stage_project(layout, stage):
    for relative in runtime_files(layout):
        dest = stage / relative
        dest.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(ROOT / relative, dest)
    # Keep the third-party license with the packaged runtime even though legal
    # files are intentionally outside the trimmed asset suffix list.
    for legal in ("THIRD_PARTY_NOTICES.md", "addons/dialogue_manager/LICENSE"):
        source = ROOT / legal
        if source.is_file():
            target = stage / legal
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(source, target)
    config = (ROOT / "project.godot").read_text(encoding="utf-8")
    config = re.sub(r"(?m)^DevShots=.*$", "", config)
    config = re.sub(r"(?m)^enabled=PackedStringArray\(.*plugin\.cfg.*$", "enabled=PackedStringArray()", config)
    (stage / "project.godot").write_text(config, encoding="utf-8")
    cache = ROOT / ".godot/imported"
    if cache.is_dir():
        # Seed only the matching import cache entries. The editor validates their checksums.
        for meta in stage.rglob("*.import"):
            for key in re.findall(r'res://\.godot/imported/([^"/]+)', meta.read_text(encoding="utf-8")):
                for asset in (cache / key, (cache / key).with_suffix(".md5")):
                    if asset.is_file():
                        target = stage / ".godot/imported" / asset.name
                        target.parent.mkdir(parents=True, exist_ok=True)
                        shutil.copy2(asset, target)

def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--engine", type=Path, required=True, help="Godot 4.7 console executable")
    manifest = ROOT / "tools/windows_runtime.txt"
    ap.add_argument("--layout", type=Path, default=manifest if manifest.exists() else ROOT,
                    help="Trimmed campus-3d tree or a list of project-relative files")
    ap.add_argument("--check", action="store_true", help="Run the packaged six-campus GPU smoke test before publishing")
    ap.add_argument("--out", type=Path, default=ROOT.parent / "Windows")
    args = ap.parse_args()
    out = args.out.resolve()
    out.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="startrail-", dir=out.parent) as temp:
        stage = Path(temp) / "project"
        package = Path(temp) / "Windows"
        package.mkdir()
        stage_project(args.layout.resolve(), stage)
        cmd = [str(args.engine.resolve()), "--headless", "--path", str(stage)]
        def run(*flags):
            log = Path(temp) / "build.log"
            result = subprocess.run([*cmd, "--log-file", str(log), *flags],
                                    creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0))
            report = log.read_text(encoding="utf-8", errors="replace")
            for line in report.splitlines():
                if "WARNING:" in line or "ERROR:" in line:
                    print(line, flush=True)
            result.check_returncode()
            if "ERROR:" in report:
                raise RuntimeError("Godot reported errors during " + flags[0])
        run("--editor", "--import")
        exe = package / "Startrail.exe"
        run("--export-release", "Windows Desktop", str(exe))
        shutil.copy2(ROOT / "tools/windows_notices.gd", stage)
        run("--script", "res://windows_notices.gd", "--", str(package / "THIRD_PARTY_NOTICES.txt"))
        third_party = ROOT / "THIRD_PARTY_NOTICES.md"
        if third_party.is_file():
            with (package / "THIRD_PARTY_NOTICES.txt").open("a", encoding="utf-8") as notices:
                notices.write("\n\n" + third_party.read_text(encoding="utf-8"))
        guide = (ROOT / "tools/Windows使用说明.txt").read_text(encoding="utf-8")
        config = (stage / "project.godot").read_text(encoding="utf-8")
        if 'config/use_custom_user_dir=true' in config:
            guide = guide.replace(r"%APPDATA%\Godot\app_userdata\科大 · 星轨", r"%APPDATA%\EastwindAcademy\Campus3D")
        (package / "使用说明.txt").write_text(guide, encoding="utf-8-sig")
        if args.check:
            log = Path(temp) / "release.log"
            subprocess.run([str(exe), "--audio-driver", "Dummy", "--position", "-16000,-16000",
                            "--disable-vsync", "--log-file", str(log), "--quit-after", "600",
                            "--", "--campus-check"], cwd=package, check=True, timeout=180,
                           creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0))
            report = log.read_text(encoding="utf-8", errors="replace")
            print(report, flush=True)
            if "CAMPUS_CHECK PASS" not in report or "ERROR:" in report:
                raise RuntimeError("Packaged game failed its six-campus smoke test")
        bundle = Path(temp) / "Startrail-Windows-x64.zip"
        with ZipFile(bundle, "w", ZIP_DEFLATED, compresslevel=6) as archive:
            for path in sorted(package.iterdir()):
                archive.write(path, path.name)
        with ZipFile(bundle) as archive:
            if archive.testzip() is not None:
                raise RuntimeError("Archive CRC check failed")
        for path in package.iterdir():
            path.replace(out / path.name)
        bundle.replace(out.parent / bundle.name)
    print("Windows release", out / "Startrail.exe", out.parent / bundle.name)

if __name__ == "__main__":
    main()
