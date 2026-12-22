///|
let corners : String = "0 0 0\n1 0 0\n0 1 0\n1 1 0\n0 0 1\n1 0 1\n0 1 1\n1 1 1"

///|
test "BOM, CRLF, tabs, inline comments, quoted hash, reordered headers" {
  let text = "\uFEFF# test\r\nDOMAIN_MAX +1.0 2e0 3.\t# end\r\nTITLE\t\"A # B\" # ignored\r\nLUT_3D_SIZE 2\r\nDOMAIN_MIN -1 .25 1E-1\r\n" +
    corners
  let lut = @moonlut.parse(text)
  assert_true(lut.title == Some("A # B"))
  assert_true(lut.size == 2)
  assert_true(lut.domain_min == { r: -1.0, g: 0.25, b: 0.1, })
  assert_true(lut.domain_max == { r: 1.0, g: 2.0, b: 3.0, })
}

///|
test "CR line endings and comments between rows" {
  let lut = @moonlut.parse(
    "LUT_3D_SIZE 2\r" + corners.replace_all(old="\n", new="\r# comment\r"),
  )
  assert_true(lut.title == None)
  assert_true(lut.domain_min == { r: 0.0, g: 0.0, b: 0.0, })
  assert_true(lut.domain_max == { r: 1.0, g: 1.0, b: 1.0, })
}

///|
fn reject(text : String, line : Int32) -> Unit raise {
  try {
    ignore(@moonlut.parse(text))
    fail("accepted invalid input \{text}")
  } catch {
    @moonlut.InvalidCube(actual, reason) => {
      assert_true(
        actual == line,
        msg="line \{actual}, wanted \{line}: \{reason}",
      )
      assert_false(reason.is_empty())
    }
    e => raise e
  }
}

///|
test "missing, repeated and late headers report the offending line" {
  reject("", 2)
  reject(corners, 1)
  reject("LUT_3D_SIZE 2\nLUT_3D_SIZE 2\n" + corners, 2)
  reject("TITLE \"bad\nLUT_3D_SIZE 2\n" + corners, 1)
  reject("TITLE \"a\" b\nLUT_3D_SIZE 2\n" + corners, 1)
  reject("TITLE \"a\"\nTITLE \"b\"\nLUT_3D_SIZE 2\n" + corners, 2)
  reject("LUT_3D_SIZE 2\n0 0 0\nDOMAIN_MIN 0 0 0", 3)
  reject("DOMAIN_MIN 0 0 0\nDOMAIN_MIN 0 0 0", 2)
  reject("LUT_3D_SIZE 2\nCOLORSPACE srgb\n" + corners, 2)
}

///|
test "size bounds and exact row count" {
  for size in ["1", "0", "-1", "130", "2.0", "2147483648", "0x2", "2 2"] {
    reject("LUT_3D_SIZE " + size + "\n" + corners, 1)
  }
  reject("LUT_3D_SIZE 2\n0 0 0", 3)
  reject("LUT_3D_SIZE 2\n" + corners + "\n1 1 1", 10)
  reject("LUT_3D_SIZE 2\n0 0\n" + corners, 2)
  reject("LUT_3D_SIZE 2\n0 0 0 0\n" + corners, 2)
}

///|
test "reject nonfinite, malformed and out-of-range values" {
  for
    bad in [
      "inf", "NaN", "1e400", "-1e38", "1_0", "0xff", "+.", "0.2.3", "1e", "--1",
    ] {
    reject("LUT_3D_SIZE 2\n0 0 " + bad + "\n" + corners, 2)
  }
}

///|
test "reject invalid per-channel ranges and non-IRIDAS variants" {
  reject("LUT_3D_SIZE 2\nDOMAIN_MIN 0 1 0\n" + corners, 2)
  reject("DOMAIN_MAX 2 1 -1\nLUT_3D_SIZE 2\n" + corners, 1)
  reject("LUT_1D_SIZE 2\nLUT_3D_SIZE 2\n" + corners, 1)
  reject("LUT_3D_SIZE 2\nLUT_3D_INPUT_RANGE 0 1\n" + corners, 2)
}
