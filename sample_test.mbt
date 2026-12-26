///|
fn close(a : @moonlut.Rgb, b : @moonlut.Rgb) -> Unit raise {
  let tol = 1.0e-12
  assert_true(
    (a.r - b.r).abs() <= tol &&
    (a.g - b.g).abs() <= tol &&
    (a.b - b.b).abs() <= tol,
    msg="got \{a.r} \{a.g} \{a.b}, expected \{b.r} \{b.g} \{b.b}",
  )
}

///|
test "identity on every corner, the diagonal, ties and all six orderings" {
  let lut = @moonlut.parse("LUT_3D_SIZE 2\n" + corners)
  let levels = [0.0, 0.13, 0.35, 0.79, 1.0]
  for r in levels {
    for g in levels {
      for b in levels {
        let p : @moonlut.Rgb = { r, g, b, }
        close(lut.sample(p, @moonlut.Trilinear), p)
        close(lut.sample(p, @moonlut.Tetrahedral), p)
      }
    }
  }
}

///|
test "per-axis domain including narrow range, negative offset and endpoint clamping" {
  let lut = @moonlut.parse(
    "DOMAIN_MIN -1 1 0.25\nDOMAIN_MAX 1 5 .75\nLUT_3D_SIZE 2\n" + corners,
  )
  for mode in [@moonlut.Trilinear, @moonlut.Tetrahedral] {
    close(lut.sample({ r: -0.5, g: 4.0, b: 0.5, }, mode), {
      r: 0.25,
      g: 0.75,
      b: 0.5,
    })
    close(lut.sample({ r: -2.0, g: 9.0, b: 0.75, }, mode), {
      r: 0.0,
      g: 1.0,
      b: 1.0,
    })
  }
}

///|
test "white corner gives product for trilinear and minimum for tetrahedral" {
  let lut = @moonlut.parse(
    "LUT_3D_SIZE 2\n0 0 0\n0 0 0\n0 0 0\n0 0 0\n0 0 0\n0 0 0\n0 0 0\n1 1 1",
  )
  let levels = [0.0, 0.12, 0.5, 0.8, 1.0]
  for r in levels {
    for g in levels {
      for b in levels {
        let p : @moonlut.Rgb = { r, g, b, }
        let f = r * g * b
        let m = if r <= g && r <= b { r } else if g <= b { g } else { b }
        close(lut.sample(p, @moonlut.Trilinear), { r: f, g: f, b: f, })
        close(lut.sample(p, @moonlut.Tetrahedral), { r: m, g: m, b: m, })
      }
    }
  }
}

///|
test "3x3x3 affine grid, red-fastest indexing and exact interior cell boundaries" {
  let buf = StringBuilder()
  buf.write_string("LUT_3D_SIZE 3\n")
  let levels = [0.0, 0.5, 1.0]
  for b in levels {
    for g in levels {
      for r in levels {
        buf.write_string("\{r} \{(3.0*g+b)/4.0} \{b}\n")
      }
    }
  }
  let lut = @moonlut.parse(buf.to_string())
  for mode in [@moonlut.Trilinear, @moonlut.Tetrahedral] {
    let results = lut.map_rgb(
      [{ r: 0.125, g: 0.25, b: 0.75, }, { r: 1.0, g: 0.5, b: 0.0, }],
      mode,
    )
    close(results[0], { r: 0.125, g: 0.375, b: 0.75, })
    close(results[1], { r: 1.0, g: 0.375, b: 0.0, })
  }
}

///|
test "nonfinite inputs map to finite endpoint samples" {
  let lut = @moonlut.parse("LUT_3D_SIZE 2\n" + corners)
  let zero = 0.0
  for mode in [@moonlut.Trilinear, @moonlut.Tetrahedral] {
    close(
      lut.sample({ r: zero / zero, g: 1.0 / zero, b: -1.0 / zero, }, mode),
      { r: 0.0, g: 1.0, b: 0.0, },
    )
  }
}

///|
test "all 256 RGB8 values survive a neutral grade with independent alpha" {
  let lut = @moonlut.parse("LUT_3D_SIZE 2\n" + corners)
  let pixels = Bytes::makei(1024, i => {
    let c = i / 4
    match i % 4 {
      0 => c.to_byte()
      1 => (255 - c).to_byte()
      2 => (17 * c % 256).to_byte()
      _ => ((c * 5 + 7) % 256).to_byte()
    }
  })
  assert_true(lut.apply_rgba8(pixels, @moonlut.Trilinear) == pixels)
  assert_true(lut.apply_rgba8(pixels, @moonlut.Tetrahedral) == pixels)
}

///|
test "an interior coordinate can round to the upper vertex of a wide domain" {
  let lut = @moonlut.parse("DOMAIN_MIN -1e20 0 0\nLUT_3D_SIZE 2\n" + corners)
  // Although r = 0 is less than 1, IEEE double rounds 1e20 + 1 to 1e20.
  // The normalized red coordinate is exactly 1, so its last cell must be used.
  let point : @moonlut.Rgb = { r: 0.0, g: 0.5, b: 0.75, }
  for mode in [@moonlut.Trilinear, @moonlut.Tetrahedral] {
    close(lut.sample(point, mode), { r: 1.0, g: 0.5, b: 0.75, })
  }
}
