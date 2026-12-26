"""Parse and sample full 130^3 and 256^3 tables with the public MoonLUT JS API."""

import argparse
from itertools import product
import math
from pathlib import Path
import re
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]

# Use runs of identical rows to build the text without a second grid or a
# giant fixture in git. Each axis switches from 0 to 1 halfway along it.
# The stored color is (R, G, B + R*G*B), so samples in the transition
# cell distinguish the two interpolation methods.
CLIENT = r"""
fn span(low : String, high : String, n : Int32) -> String {
  low.repeat(n / 2) + high.repeat(n - n / 2)
}

fn grid(n : Int32) -> String {
  let blue0 = span(
    span("0 0 0\n", "1 0 0\n", n),
    span("0 1 0\n", "1 1 0\n", n),
    n,
  )
  let blue1 = span(
    span("0 0 1\n", "1 0 1\n", n),
    span("0 1 1\n", "1 1 2\n", n),
    n,
  )
  "LUT_3D_SIZE \{n}\n" + span(blue0, blue1, n)
}

fn main {
  let n = SIZE
  let lut = try! @moonlut.parse(grid(n))
  println(lut.size)
  for p in [POINTS] {
    let a = lut.sample(p, @moonlut.Trilinear)
    let b = lut.sample(p, @moonlut.Tetrahedral)
    println("\{a.r} \{a.g} \{a.b} \{b.r} \{b.g} \{b.b}")
  }
}
"""


def prepare(work):
    # Build the current checkout in isolation, without changing its package
    # layout or accidentally resolving the previously published version.
    lib = work / "lib"
    lib.mkdir()
    for source in [ROOT / "moon.mod", ROOT / "moon.pkg", *ROOT.glob("*.mbt")]:
        shutil.copyfile(source, lib / source.name)
    manifest = (lib / "moon.mod").read_text(encoding="utf-8")
    version = re.search(r'^version\s*=\s*"([^"]+)"', manifest, re.M)[1]
    (work / "moon.work").write_text('members = [ "lib", "client" ]\n', encoding="utf-8")
    client = work / "client"
    client.mkdir()
    module = "dinecillaelianna-stack/moonlut"
    (client / "moon.mod").write_text(
        'name = "local/large"\nversion = "0.0.1"\n'
        f'import {{ "{module}@{version}", }}\n',
        encoding="utf-8",
    )
    (client / "moon.pkg").write_text(
        f'import {{ "{module}", }}\npkgtype(kind: "executable")\n',
        encoding="utf-8",
    )
    return client


def verify(client, n):
    # Map fractional offsets in the single transition cell to input RGB.
    cases = [(p, p) for p in product((0.0, 1.0), repeat=3)]
    for offsets in [(0.25, 0.5, 0.75), (0.875, 0.625, 0.125)]:
        point = tuple((n // 2 - 1 + f) / (n - 1) for f in offsets)
        cases.append((point, offsets))
    points = ",\n".join(
        f"@moonlut.Rgb::{{ r: {r}, g: {g}, b: {b} }}" for (r, g, b), _ in cases
    )
    source = CLIENT.replace("let n = SIZE", f"let n = {n}").replace("POINTS", points)
    (client / "main.mbt").write_text(source, encoding="utf-8")
    print(f"Parsing {n}^3 ({n**3:,} rows) ...", flush=True)
    lines = subprocess.check_output(
        ["moon", "run", ".", "--target", "js"], cwd=client, encoding="utf-8"
    ).splitlines()
    if len(lines) != 1 + len(cases) or lines[0] != str(n):
        raise SystemExit(f"Unexpected grid size or sample count: {lines}")
    for (point, (r, g, b)), line in zip(cases, lines[1:]):
        actual = tuple(map(float, line.split()))
        expected = (r, g, b + r * g * b, r, g, b + min(r, g, b))
        if len(actual) != 6 or not all(
            math.isclose(a, e, rel_tol=0, abs_tol=1e-10) for a, e in zip(actual, expected)
        ):
            raise SystemExit(f"{n}^3 {point}: expected {expected}, got {actual}")
    print(f"Passed {n}^3: 8 corners + 2 interior points, both interpolation methods.")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("sizes", nargs="*", type=int, default=[130, 256])
    sizes = parser.parse_args().sizes
    if any(n < 2 or n > 256 for n in sizes):
        parser.error("sizes must be in 2..256")
    with tempfile.TemporaryDirectory() as directory:
        client = prepare(Path(directory))
        for n in sizes:
            verify(client, n)


if __name__ == "__main__":
    main()
