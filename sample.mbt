///|
/// Clamp input coordinates to the declared domain, then interpolate.
/// NaN uses the lower endpoint on its axis. Float output is not clipped.
pub fn Lut3D::sample(self : Lut3D, color : Rgb, method : Interpolation) -> Rgb {
  let n = self.size
  let (r, x) = axis(color.r, self.domain_min.r, self.domain_max.r, n)
  let (g, y) = axis(color.g, self.domain_min.g, self.domain_max.g, n)
  let (b, z) = axis(color.b, self.domain_min.b, self.domain_max.b, n)
  let plane = n * n
  let base = r + g * n + b * plane
  let v = self.grid
  match method {
    Trilinear => {
      let top = base + plane
      let a = mix(v[base], v[base + 1], x)
      let b1 = mix(v[base + n], v[base + n + 1], x)
      let c = mix(v[top], v[top + 1], x)
      let d = mix(v[top + n], v[top + n + 1], x)
      mix(mix(a, b1, y), mix(c, d, y), z)
    }
    Tetrahedral => {
      // Descending fractional coordinates select a path along the three
      // unit edges from 000 to 111. Keep the axis strides with the weights.
      let (s, t, u, i, j) = if x >= y {
        if y >= z {
          (x, y, z, 1, n)
        } else if x >= z {
          (x, z, y, 1, plane)
        } else {
          (z, x, y, plane, 1)
        }
      } else if x >= z {
        (y, x, z, n, 1)
      } else if y >= z {
        (y, z, x, n, plane)
      } else {
        (z, y, x, plane, n)
      }
      let a = v[base]
      let b1 = v[base + i]
      let c = v[base + i + j]
      let d = v[base + 1 + n + plane]
      let wa = 1.0 - s
      let wb = s - t
      let wc = t - u
      {
        r: wa * a.r + wb * b1.r + wc * c.r + u * d.r,
        g: wa * a.g + wb * b1.g + wc * c.g + u * d.g,
        b: wa * a.b + wb * b1.b + wc * c.b + u * d.b,
      }
    }
  }
}

///|
/// Represent the upper endpoint as (last cell, 1), so all eight reads are valid.
fn axis(v : Double, lo : Double, hi : Double, size : Int32) -> (Int32, Double) {
  if v.is_nan() || v <= lo {
    return (0, 0.0)
  }
  if v >= hi {
    return (size - 2, 1.0)
  }
  let q = (v - lo) / (hi - lo) * (size - 1).to_double()
  let cell = q.to_int()
  if cell >= size - 1 {
    (size - 2, 1.0)
  } else {
    (cell, q - cell.to_double())
  }
}

///|
fn mix(a : Rgb, b : Rgb, t : Double) -> Rgb {
  let s = 1.0 - t
  { r: s * a.r + t * b.r, g: s * a.g + t * b.g, b: s * a.b + t * b.b, }
}
