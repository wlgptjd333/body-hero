"""배포 묶음: 웹캠 프로그램이 부르는 파일이 하나도 빠지지 않는지."""
import ast
import sys
import tempfile
import unittest
import zipfile
from pathlib import Path

TOOLS = Path(__file__).resolve().parents[2] / "tools"
sys.path.insert(0, str(TOOLS))
import release  # noqa: E402


def local_imports(name: str, seen: set) -> set:
    """name.py가 불러오는 tools 안의 파일들 (이어서 불러오는 것까지)"""
    if name in seen:
        return seen
    seen.add(name)
    for node in ast.walk(ast.parse((TOOLS / name).read_text(encoding="utf-8"))):
        mods = [a.name for a in node.names] if isinstance(node, ast.Import) else [node.module or ""] if isinstance(node, ast.ImportFrom) else []
        for m in mods:
            if (TOOLS / f"{m}.py").is_file():
                local_imports(f"{m}.py", seen)
    return seen


class Release(unittest.TestCase):
    def test_everything_the_bridge_imports_is_shipped(self):
        needed = local_imports("webcam_bridge.py", set()) | local_imports("list_cameras.py", set())
        self.assertEqual(needed - set(release.FILES), set())

    def test_zip_holds_game_and_tools(self):
        with tempfile.TemporaryDirectory() as d:
            out = Path(d) / "BodyHero"
            out.mkdir()
            (out / "Body Hero.exe").write_bytes(b"x")
            release.main([str(out)])
            with zipfile.ZipFile(Path(d) / "BodyHero.zip") as z:
                names = set(z.namelist())
            self.assertIn("BodyHero/Body Hero.exe", names)
            for f in release.FILES:
                self.assertIn(f"BodyHero/tools/{f}", names)

    def test_refuses_a_folder_without_the_game(self):
        with tempfile.TemporaryDirectory() as d, self.assertRaises(SystemExit):
            release.main([d])


if __name__ == "__main__":
    unittest.main()
