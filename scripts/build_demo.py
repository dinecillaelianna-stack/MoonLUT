"""Build one offline HTML document from the MoonBit JS target and our fixtures."""
import argparse
import json
from pathlib import Path
import subprocess

ROOT = Path(__file__).resolve().parents[1]
BUILD = ROOT / "_build/js/release/build/cmd/web/web.js"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, default=ROOT / "_build/MoonLUT.html")
    dest = parser.parse_args().output
    subprocess.run(
        ["moon", "build", "cmd/web", "--target", "js", "--release", "--deny-warn"],
        cwd=ROOT, check=True,
    )
    js = BUILD.read_text(encoding="utf8")
    tables = {key: (ROOT / "examples" / (file + ".cube")).read_text(encoding="utf8")
              for key, file in (("white", "white-corner"), ("swap", "swap"), ("film", "warm"))}
    page = (ROOT / "examples/compare.html.in").read_text(encoding="utf8")
    rows = json.dumps(tables, ensure_ascii=True).replace("<", r"\u003c")
    script = "(()=>{\n" + js + "\n})();"
    if "</script" in script.lower():
        raise ValueError("Unexpected script terminator in the compiler output")
    page = page.replace("/*__MOONLUT__*/", script).replace("/*__TABLES__*/", rows)
    license_text = (ROOT / "LICENSE").read_text(encoding="utf8")
    dest.parent.mkdir(exist_ok=True, parents=True)
    dest.write_text(page + "\n<!--\n" + license_text + "\n-->\n", encoding="utf8")
    print(dest)


if __name__ == "__main__":
    main()
