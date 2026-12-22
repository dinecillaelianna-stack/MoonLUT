///|
test "RGB and RGBA swap channels without mutating the source or alpha" {
  let lut = @moonlut.parse(
    "LUT_3D_SIZE 2\n0 0 0\n0 0 1\n0 1 0\n0 1 1\n1 0 0\n1 0 1\n1 1 0\n1 1 1",
  )
  let src = b"\xff\x80\x00\x00\x04\x03\x02\xfe"
  for mode in [@moonlut.Trilinear, @moonlut.Tetrahedral] {
    assert_true(lut.apply_rgb8(b"\x0a\x6f\x20", mode) == b"\x20\x6f\x0a")
    assert_true(
      lut.apply_rgba8(src, mode) == b"\x00\x80\xff\x00\x02\x03\x04\xfe",
    )
    assert_true(src == b"\xff\x80\x00\x00\x04\x03\x02\xfe")
    assert_true(lut.apply_rgba8(b"", mode) == b"")
  }
}

///|
test "preserve overrange float values, saturate byte output and round half up" {
  let lut = @moonlut.parse(
    "LUT_3D_SIZE 2\n-1 .5 2\n1 0 0\n0 1 0\n1 1 0\n0 0 1\n1 0 1\n0 1 1\n1 1 1",
  )
  let origin : @moonlut.Rgb = { r: 0.0, g: 0.0, b: 0.0, }
  close(lut.sample(origin, @moonlut.Trilinear), { r: -1.0, g: 0.5, b: 2.0, })
  assert_true(
    lut.apply_rgb8(b"\x00\x00\x00", @moonlut.Tetrahedral) == b"\x00\x80\xff",
  )
}

///|
test "partial last pixel returns the length and stride" {
  let lut = @moonlut.parse("LUT_3D_SIZE 2\n" + corners)
  try {
    ignore(lut.apply_rgb8(b"1234", @moonlut.Trilinear))
    fail("truncated RGB buffer accepted")
  } catch {
    @moonlut.InvalidBuffer(4, 3) => ()
    e => raise e
  }
  try {
    ignore(lut.apply_rgba8(b"123", @moonlut.Tetrahedral))
    fail("truncated RGBA buffer accepted")
  } catch {
    @moonlut.InvalidBuffer(3, 4) => ()
    e => raise e
  }
}
