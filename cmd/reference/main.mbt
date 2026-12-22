///|
fn triplet(v : @moonlut.Rgb) -> String {
  "\{v.r} \{v.g} \{v.b}"
}

///|
// Stdout is the input protocol for scripts/verify_ffmpeg.py.
fn main {
  let nodes = [0.0, 0.25, 0.5, 0.75, 1.0]
  let size = nodes.length()
  let cube = StringBuilder()
  cube.write_string("LUT_3D_SIZE \{size}\n")
  println(size)
  // Red varies fastest. Mixed terms make the two interpolators disagree
  // away from lattice points. Distinct coefficients expose axis swaps.
  for b in nodes {
    for g in nodes {
      for r in nodes {
        let x = 0.63 * r + 0.27 * g * b + 0.07 * g
        let y = 0.47 * g + 0.42 * b * r + 0.08 * b
        let z = 0.58 * b + 0.32 * r * g + 0.06 * r
        let line = "\{x} \{y} \{z}"
        cube.write_string(line + "\n")
        println(line)
      }
    }
  }
  let lut = try! @moonlut.parse(cube.to_string())
  // Include grid boundaries, ties and each strict ordering of the fractions.
  let levels = [
    0.0, 0.013, 0.091, 0.18, 0.25, 0.37, 0.42, 0.5, 0.56, 0.62, 0.71, 0.75, 0.82,
    0.88, 0.99, 1.0,
  ]
  for b in levels {
    for g in levels {
      for r in levels {
        let p = @moonlut.Rgb::{ r, g, b, }
        let tri = lut.sample(p, @moonlut.Trilinear)
        let tet = lut.sample(p, @moonlut.Tetrahedral)
        println("\{triplet(p)} \{triplet(tri)} \{triplet(tet)}")
      }
    }
  }
}
