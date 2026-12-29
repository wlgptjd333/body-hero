"""배포판에 함께 넣는 Windows용 파이썬(tools/python_embed)을 만든다. 어느 운영체제에서나 된다.

    python tools/build_python_embed.py
    python tools/build_python_embed.py --base python-3.10.11-embed-amd64.zip   # 이미 받아 둔 파이썬으로

python.org의 임베디드 파이썬에 requirements.txt의 Windows용 꾸러미를 풀어 넣는다. 설치 프로그램은 돌리지 않는다.
"""
import argparse
import io
import shutil
import subprocess
import sys
import tempfile
import urllib.request
import zipfile
from pathlib import Path

VERSION = "3.10.11"
URL = f"https://www.python.org/ftp/python/{VERSION}/python-{VERSION}-embed-amd64.zip"
TOOLS = Path(__file__).resolve().parent
OUT = TOOLS / "python_embed"
# ".."은 tools 폴더. 그래야 인식 프로그램이 옆 파일을 불러온다
PTH = "python310.zip\n.\n..\n\nimport site\n"
# 게임이 읽는 출력이 한글 Windows에서도 UTF-8이도록
SITECUSTOMIZE = """import sys
for stream in (sys.stdin, sys.stdout, sys.stderr):
    try:
        stream.reconfigure(encoding="utf-8")
    except Exception:
        pass
"""


def wheel_path(name: str):
    """wheel 안의 경로가 site-packages 어디로 가는지. 넣지 않을 것은 None."""
    parts = name.split("/")
    if parts[0].endswith(".data"):
        return "/".join(parts[2:]) if parts[1] in ("purelib", "platlib") else None
    return name


def unpack(archive: zipfile.ZipFile, dst: Path, rename=lambda name: name) -> None:
    for info in archive.infolist():
        name = rename(info.filename)
        if info.is_dir() or not name:
            continue
        target = (dst / name).resolve()
        if dst.resolve() not in target.parents:
            sys.exit(f"묶음 밖을 가리키는 파일이 있습니다: {info.filename}")
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_bytes(archive.read(info))


def main(argv=None) -> None:
    ap = argparse.ArgumentParser(description="배포판에 넣을 Windows용 파이썬을 만든다")
    ap.add_argument("--base", type=Path, help="이미 받아 둔 임베디드 파이썬 zip")
    a = ap.parse_args(argv)
    base = a.base.read_bytes() if a.base else urllib.request.urlopen(URL).read()
    if OUT.exists():
        shutil.rmtree(OUT)
    with zipfile.ZipFile(io.BytesIO(base)) as z:
        unpack(z, OUT)
    (OUT / "python310._pth").write_text(PTH, encoding="utf-8")
    packages = OUT / "Lib" / "site-packages"
    with tempfile.TemporaryDirectory() as d:
        subprocess.run([sys.executable, "-m", "pip", "download", "-q", "-d", d, "--platform", "win_amd64", "--python-version", "3.10",
                        "--implementation", "cp", "--only-binary=:all:", "-r", str(TOOLS / "requirements.txt")], check=True)
        for wheel in sorted(Path(d).glob("*.whl")):
            with zipfile.ZipFile(wheel) as z:
                unpack(z, packages, wheel_path)
    (packages / "sitecustomize.py").write_text(SITECUSTOMIZE, encoding="utf-8")
    print(f"{OUT}  ({sum(f.stat().st_size for f in OUT.rglob('*') if f.is_file()) / 1e6:.0f} MB)")


if __name__ == "__main__":
    main()
