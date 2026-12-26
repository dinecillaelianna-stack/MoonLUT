///|
/// Read one IRIDAS-style 3D .cube from text. All headers must precede
/// the red-fastest table. The parser never interpolates or clamps stored values.
pub fn parse(text : String) -> Lut3D raise LutError {
  // Yield views of the original text, including for CRLF and classic CR files.
  let mut pos = 0
  let len = text.length()
  parse_lines(
    Iter(() => {
      guard pos <= len else { None }
      let start = pos
      while pos < len && text[pos] != 10 && text[pos] != 13 {
        pos += 1
      }
      let line = text[start:pos]
      if pos + 1 < len && text[pos] == 13 && text[pos + 1] == 10 {
        pos += 1
      }
      pos += 1
      Some(line)
    }),
  )
}

///|
/// Parse one logical line per iterator element, including blank lines.
/// Callers can generate lines lazily to avoid holding the entire source text.
/// The returned LUT owns its data and does not retain the source lines.
pub fn parse_lines(lines : Iter[StringView]) -> Lut3D raise LutError {
  let mut title : String? = None
  let mut lo : Rgb = { r: 0.0, g: 0.0, b: 0.0, }
  let mut hi : Rgb = { r: 1.0, g: 1.0, b: 1.0, }
  let mut has_min = false
  let mut has_max = false
  let mut domain_line = 1
  let mut n = 0
  let mut line = 0
  let rows : Grid = { blocks: [], count: 0, }
  let tokens : Array[StringView] = []
  for raw in lines {
    line += 1
    let raw = if line == 1 { raw.trim_start(chars="\uFEFF") } else { raw }
    let trimmed = raw.trim()
    if trimmed.is_empty() || trimmed.has_prefix("#") {
      continue
    }
    // A quoted title may itself contain '#'. Find its closing quote first.
    if trimmed.has_prefix("TITLE") {
      if rows.count > 0 || title is Some(_) {
        raise InvalidCube(line, "duplicate or misplaced TITLE")
      }
      let tail = trimmed[5:]
      guard tail.has_prefix(" ") || tail.has_prefix("\t") else {
        raise InvalidCube(line, "expected space after TITLE")
      }
      guard tail.trim().strip_prefix("\"") is Some(body) else {
        raise InvalidCube(line, "expected quoted TITLE")
      }
      guard body.split_once("\"") is Some((name, rest)) else {
        raise InvalidCube(line, "unterminated TITLE")
      }
      if !rest.trim().is_empty() && !rest.trim().has_prefix("#") {
        raise InvalidCube(line, "trailing text after TITLE")
      }
      title = Some(name.to_owned())
      continue
    }
    let content = match trimmed.split_once("#") {
      Some((left, _)) => left
      None => trimmed
    }
    tokens.clear()
    for part in content.split("\t") {
      for word in part.split(" ") {
        if !word.is_empty() {
          if tokens.length() == 4 {
            raise InvalidCube(line, "too many fields")
          }
          tokens.push(word)
        }
      }
    }
    guard tokens.length() > 0 else { continue }
    match tokens[0] {
      "LUT_3D_SIZE" => {
        if n != 0 || tokens.length() != 2 {
          raise InvalidCube(line, "duplicate or malformed LUT_3D_SIZE")
        }
        for c in tokens[1] {
          if c < '0' || c > '9' {
            raise InvalidCube(line, "expected integer grid size")
          }
        }
        n = @string.parse_int(tokens[1], radix=10) catch {
          _ => raise InvalidCube(line, "invalid grid size")
        }
        if n < 2 || n > 256 {
          raise InvalidCube(line, "grid size must be 2..256")
        }
      }
      "DOMAIN_MIN" | "DOMAIN_MAX" => {
        let lower = tokens[0] == "DOMAIN_MIN"
        if rows.count != 0 || (if lower { has_min } else { has_max }) {
          raise InvalidCube(line, "duplicate or misplaced domain")
        }
        let v = triple(tokens, 1, line)
        if lower {
          lo = v
          has_min = true
        } else {
          hi = v
          has_max = true
        }
        domain_line = line
      }
      "LUT_1D_SIZE" | "LUT_1D_INPUT_RANGE" | "LUT_3D_INPUT_RANGE" =>
        raise InvalidCube(
          line, "unsupported LUT variant, use a single 3D table with DOMAIN_MIN/MAX",
        )
      _ => {
        if n == 0 {
          raise InvalidCube(line, "expected LUT_3D_SIZE before data")
        }
        if rows.count >= n * n * n {
          raise InvalidCube(line, "too many rows")
        }
        rows.push(triple(tokens, 0, line), n * n * n)
      }
    }
  }
  if n == 0 {
    raise InvalidCube(line + 1, "missing LUT_3D_SIZE")
  }
  if lo.r >= hi.r || lo.g >= hi.g || lo.b >= hi.b {
    raise InvalidCube(
      domain_line, "each domain minimum must be below its maximum",
    )
  }
  if rows.count != n * n * n {
    raise InvalidCube(line + 1, "expected \{n*n*n} rows, got \{rows.count}")
  }
  { size: n, title, domain_min: lo, domain_max: hi, grid: rows, }
}

///|
fn triple(
  tokens : Array[StringView],
  start : Int32,
  line : Int32,
) -> Rgb raise LutError {
  if tokens.length() != start + 3 {
    raise InvalidCube(line, "expected three color components")
  }
  {
    r: decimal(tokens[start], line),
    g: decimal(tokens[start + 1], line),
    b: decimal(tokens[start + 2], line),
  }
}

///|
fn decimal(token : StringView, line : Int32) -> Double raise LutError {
  // Small integer components occur frequently in masks and identity edges.
  if token.length() == 1 && token[0] >= 48 && token[0] <= 57 {
    return (token[0].to_int() - 48).to_double()
  }
  for c in token {
    if !(('0' <= c && c <= '9') ||
      c == '.' ||
      c == '+' ||
      c == '-' ||
      c == 'e' ||
      c == 'E') {
      raise InvalidCube(line, "expected a decimal number")
    }
  }
  let value = @string.parse_double(token) catch {
    _ => raise InvalidCube(line, "invalid decimal number")
  }
  if !value.is_finite() || value.abs() > 1.0e37 {
    raise InvalidCube(line, "component outside +/-1e37")
  }
  value
}
