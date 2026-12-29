"""Godot에서 내보낸 폴더에 웹캠 인식 프로그램을 넣고, 나눠 줄 zip으로 묶는다.

    python tools/release.py build/BodyHero
    python tools/release.py build/BodyHero --with-python   # 받는 사람이 파이썬을 따로 내려받지 않게 (배포할 때)

어느 운영체제에서나 된다. 파이썬 기본 기능만 쓴다.
"""
import argparse
import shutil
import sys
import zipfile
from pathlib import Path

TOOLS = Path(__file__).resolve().parent
# 게임이 켜는 프로그램과 거기서 쓰는 파일. 나머지는 개발용이라 넣지 않는다
FILES = [
    "webcam_bridge.py", "action_decider.py", "arm_motion.py", "cv_capture.py", "game_link.py", "list_cameras.py",
    "player_tracker.py", "pose_class_names.py", "pose_model.py", "pose_model.npz", "pose_landmarker.task",
    "pose_normalize.py", "run_python.bat", "README.txt",
]
PYTHON = "python_embed"


def copy_tools(export_dir: Path, with_python: bool) -> Path:
    dst = export_dir / "tools"
    dst.mkdir(exist_ok=True)
    for name in FILES:
        shutil.copy2(TOOLS / name, dst / name)
    if with_python:
        if not (TOOLS / PYTHON / "python.exe").is_file():
            sys.exit(f"{TOOLS / PYTHON}에 파이썬이 없습니다. 먼저 tools/build_python_embed.py로 만드세요.")
        shutil.copytree(TOOLS / PYTHON, dst / PYTHON, dirs_exist_ok=True, ignore=shutil.ignore_patterns("__pycache__"))
    shutil.copytree(TOOLS.parent / "licenses", export_dir / "licenses", dirs_exist_ok=True, ignore=shutil.ignore_patterns(".*"))
    shutil.copy2(TOOLS.parent / "LICENSE", export_dir / "licenses" / "Body Hero.txt")
    return dst


def make_zip(export_dir: Path) -> Path:
    out = export_dir.with_name(export_dir.name + ".zip")
    with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED) as z:
        for f in sorted(p for p in export_dir.rglob("*") if p.is_file() and "__pycache__" not in p.parts):
            z.write(f, Path(export_dir.name) / f.relative_to(export_dir))
    return out


def main(argv=None) -> None:
    ap = argparse.ArgumentParser(description="내보낸 게임을 나눠 줄 zip으로 묶는다")
    ap.add_argument("export_dir", type=Path, help="Godot에서 내보낸 실행 파일이 있는 폴더")
    ap.add_argument("--with-python", action="store_true", help="tools/python_embed도 넣는다")
    a = ap.parse_args(argv)
    export_dir = a.export_dir.resolve()
    if not any(export_dir.glob("*.exe")):
        sys.exit(f"{export_dir}에 .exe가 없습니다. 먼저 Godot에서 이 폴더로 내보내세요.")
    copy_tools(export_dir, a.with_python)
    out = make_zip(export_dir)
    print(f"{out}  ({out.stat().st_size / 1e6:.0f} MB)")


if __name__ == "__main__":
    main()
