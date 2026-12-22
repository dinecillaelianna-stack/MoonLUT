///|
fn channel(token : String) -> Double {
  let v = @string.parse_double(token) catch {
    _ => {
      println("Invalid number: \{token}")
      @env.exit(2)
    }
  }
  if !v.is_finite() {
    println("Expected a finite input")
    @env.exit(2)
  }
  v
}

///|
async fn main {
  let args = @env.args()
  if args.length() != 5 {
    println("Usage: probe FILE.cube R G B")
    @env.exit(2)
  }
  let text = @fs.read_text(args[1]) catch {
    _ => {
      println("Cannot read \{args[1]} as UTF-8")
      @env.exit(1)
    }
  }
  let lut = @moonlut.parse(text) catch {
    @moonlut.InvalidCube(line, reason) => {
      println("\{args[1]}:\{line}: \{reason}")
      @env.exit(1)
    }
    _ => {
      println("Invalid LUT")
      @env.exit(1)
    }
  }
  let p : @moonlut.Rgb = {
    r: channel(args[2]),
    g: channel(args[3]),
    b: channel(args[4]),
  }
  println("Grid: \{lut.size} x \{lut.size} x \{lut.size}")
  let tri = lut.sample(p, @moonlut.Trilinear)
  let tet = lut.sample(p, @moonlut.Tetrahedral)
  println("Trilinear:   \{tri.r} \{tri.g} \{tri.b}")
  println("Tetrahedral: \{tet.r} \{tet.g} \{tet.b}")
}
