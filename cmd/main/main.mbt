///|
/// Demonstrate why the choice of interpolation matters.
fn main {
  let cube = "TITLE \"White corner\"\nLUT_3D_SIZE 2\n0 0 0\n0 0 0\n0 0 0\n0 0 0\n0 0 0\n0 0 0\n0 0 0\n1 1 1"
  let lut = try! @moonlut.parse(cube)
  let p : @moonlut.Rgb = { r: 0.5, g: 0.5, b: 0.5, }
  let tri = lut.sample(p, @moonlut.Trilinear)
  let tet = lut.sample(p, @moonlut.Tetrahedral)
  println("Input          RGB  \{p.r} \{p.g} \{p.b}")
  println("Trilinear      RGB  \{tri.r} \{tri.g} \{tri.b}")
  println("Tetrahedral    RGB  \{tet.r} \{tet.g} \{tet.b}")
  let pixels = b"\x80\x80\x80\x40"
  let out = try! lut.apply_rgba8(pixels, @moonlut.Trilinear)
  println(
    "8-bit RGBA     128 128 128 64 -> \{out[0].to_int()} \{out[1].to_int()} \{out[2].to_int()} \{out[3].to_int()}",
  )
}
