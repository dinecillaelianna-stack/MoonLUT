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
test "all Cube 1.0 grid sizes require exactly N cubed rows" {
  // A single row exercises the size check without constructing the full grid.
  for n in 2..<=256 {
    try {
      ignore(@moonlut.parse("LUT_3D_SIZE \{n}\n0 0 0"))
      fail("accepted truncated grid of size \{n}")
    } catch {
      @moonlut.InvalidCube(line, reason) => {
        assert_true(line == 3, msg="size \{n}, line \{line}: \{reason}")
        assert_true(reason == "expected \{n*n*n} rows, got 1", msg=reason)
      }
      e => raise e
    }
  }
}

///|
test "size bounds and exact row count" {
  for size in ["1", "0", "-1", "257", "2.0", "2147483648", "0x2", "2 2"] {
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

///|
test "lazy input reads across two storage blocks and the final partial block" {
  let mut row = -1
  let lut = @moonlut.parse_lines(
    Iter(() => {
      let i = row
      row += 1
      if i == -1 {
        Some("LUT_3D_SIZE 17")
      } else if i < 17 * 17 * 17 {
        Some("\{i} \{i % 17} \{i / 289}"[:])
      } else {
        None
      }
    }),
  )
  // 4095 = 15 + 2 * 17 + 14 * 289. The next red vertex starts a new block.
  let p : @moonlut.Rgb = { r: 15.5 / 16.0, g: 2.0 / 16.0, b: 14.0 / 16.0, }
  let end : @moonlut.Rgb = { r: 1.0, g: 1.0, b: 1.0, }
  for mode in [@moonlut.Trilinear, @moonlut.Tetrahedral] {
    assert_true(lut.sample(p, mode) == { r: 4095.5, g: 15.5, b: 14.0, })
    assert_true(lut.sample(end, mode) == { r: 4912.0, g: 16.0, b: 16.0, })
  }
}

///|
test "mixed CR, CRLF and LF count physical lines, including empty lines" {
  reject("# comment\r\nLUT_3D_SIZE 256\r\r\n0 0 0\nbad", 5)
  reject("LUT_3D_SIZE 130\r\n0 0 0\r", 4)
}

///|
test "bad title delimiters and a fifth data field identify the offending line" {
  for
    (row, expected) in [
      ("TITLE\"no separator\"", "expected space after TITLE"),
      ("TITLE unquoted", "expected quoted TITLE"),
      ("0 0 0 1 1", "too many fields"),
    ] {
    try {
      ignore(
        @moonlut.parse("LUT_3D_SIZE 2\n# comment\n" + row + "\n" + corners),
      )
      fail("accepted malformed row \{row}")
    } catch {
      @moonlut.InvalidCube(line, reason) => {
        assert_true(
          line == 3,
          msg="unexpected error on line \{line}: \{reason}",
        )
        assert_true(
          reason == expected,
          msg="expected \{expected}, got \{reason}",
        )
      }
      e => raise e
    }
  }
}
