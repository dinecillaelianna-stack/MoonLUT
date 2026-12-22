"""Compare the MoonBit library against FFmpeg's lut3d on synthetic RGB data."""

import math
from pathlib import Path
import shutil
import struct
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[1]
TOLERANCE = 2e-6  # FFmpeg's planar RGB filter uses single precision.


def find_ffmpeg():
    path = shutil.which("ffmpeg")
    if path:
        return path
    try:
        import imageio_ffmpeg
    except ImportError:
        sys.exit("Install ffmpeg on PATH or run python -m pip install imageio-ffmpeg")
    return imageio_ffmpeg.get_ffmpeg_exe()


def moon_data():
    result = subprocess.check_output(
        ["moon", "run", "cmd/reference", "--target", "js"], cwd=ROOT, encoding="utf-8"
    )
    lines = result.splitlines()
    size = int(lines[0])
    end = 1 + size**3
    cube = "\n".join([f"LUT_3D_SIZE {size}", *lines[1:end]]) + "\n"
    rows = [tuple(map(float, line.split())) for line in lines[end:]]
    if len(rows) != 4096 or any(len(row) != 9 for row in rows):
        sys.exit("Expected 4096 complete RGB samples from cmd/reference")
    if not all(math.isfinite(x) for row in rows for x in row):
        sys.exit("Non-finite value in MoonLUT samples")
    if all(row[3:6] == row[6:] for row in rows):
        sys.exit("Fixture failed to distinguish the two interpolation methods")
    return cube, rows


def compare(ffmpeg, directory, rows, mode, offset):
    # gbrpf32le stores three planes, not interleaved pixels. Pass one scanline
    # with no codec, color conversion, integer quantization or SIMD tail path.
    n = len(rows)
    plane_order = (1, 2, 0)
    frame = struct.Struct(f"<{3 * n}f")
    src = frame.pack(*(row[c] for c in plane_order for row in rows))
    command = [
        ffmpeg, "-v", "error", "-cpuflags", "0",
        "-f", "rawvideo", "-pix_fmt", "gbrpf32le", "-s", f"{n}x1", "-i", "pipe:0",
        "-vf", f"lut3d=file=test.cube:interp={mode}",
        "-pix_fmt", "gbrpf32le", "-f", "rawvideo", "pipe:1",
    ]
    data = subprocess.check_output(command, input=src, cwd=directory, timeout=30)
    output = frame.unpack(data)
    if not all(map(math.isfinite, output)):
        sys.exit(f"Non-finite FFmpeg output for {mode}")
    error, i, c = max(
        (abs(output[plane * n + i] - row[offset + c]), i, c)
        for plane, c in enumerate(plane_order)
        for i, row in enumerate(rows)
    )
    print(f"{mode}: {n} RGB samples, max abs error {error:.3g} (limit {TOLERANCE:g})")
    if error > TOLERANCE:
        actual = output[plane_order.index(c) * n + i]
        print(f"  RGB {rows[i][:3]}, {'RGB'[c]}: MoonLUT={rows[i][offset+c]}, FFmpeg={actual}")
    return error <= TOLERANCE


def main():
    ffmpeg = find_ffmpeg()
    cube, rows = moon_data()
    with tempfile.TemporaryDirectory() as directory:
        (Path(directory) / "test.cube").write_text(cube, encoding="ascii")
        tri = compare(ffmpeg, directory, rows, "trilinear", 3)
        tet = compare(ffmpeg, directory, rows, "tetrahedral", 6)
    if not (tri and tet):
        sys.exit(1)


if __name__ == "__main__":
    main()
