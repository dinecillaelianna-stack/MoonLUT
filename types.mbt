///|
/// A color in the numerical space used by the LUT. No transfer function is applied.
#derive(Eq, Debug)
pub(all) struct Rgb {
  r : Double
  g : Double
  b : Double
}

///|
/// How to interpolate a point inside a grid cell.
#derive(Eq, Debug)
pub(all) enum Interpolation {
  Trilinear
  Tetrahedral
}

///|
/// A validated, red-fastest 3D lattice. The grid is hidden from callers.
pub struct Lut3D {
  size : Int32
  title : String?
  domain_min : Rgb
  domain_max : Rgb
  priv grid : Array[Rgb]
}

///|
/// Parse failures include the one-based line number. A missing row points to EOF.
#derive(Debug)
pub(all) suberror LutError {
  InvalidCube(Int32, String)
  InvalidBuffer(Int32, Int32)
}
