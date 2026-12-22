///|
/// Apply to a batch of floating point samples without changing the input.
pub fn Lut3D::map_rgb(
  self : Lut3D,
  colors : ArrayView[Rgb],
  mode : Interpolation,
) -> Array[Rgb] {
  Array::makei(colors.length(), i => self.sample(colors[i], mode))
}

///|
/// Transform tightly packed 8-bit RGB pixels. Raises InvalidBuffer(length,3)
/// if the last pixel is incomplete. Byte outputs saturate and round half up.
pub fn Lut3D::apply_rgb8(
  self : Lut3D,
  pixels : Bytes,
  mode : Interpolation,
) -> Bytes raise LutError {
  self.transform_bytes(pixels, 3, mode)
}

///|
/// Transform unpremultiplied 8-bit RGBA. Copy every alpha byte unchanged.
pub fn Lut3D::apply_rgba8(
  self : Lut3D,
  pixels : Bytes,
  mode : Interpolation,
) -> Bytes raise LutError {
  self.transform_bytes(pixels, 4, mode)
}

///|
fn Lut3D::transform_bytes(
  self : Lut3D,
  pixels : Bytes,
  stride : Int32,
  mode : Interpolation,
) -> Bytes raise LutError {
  if pixels.length() % stride != 0 {
    raise InvalidBuffer(pixels.length(), stride)
  }
  let out = FixedArray::make(pixels.length(), b'\x00')
  for i = 0; i < pixels.length(); i = i + stride {
    let rgb : Rgb = {
      r: pixels[i].to_int().to_double() / 255.0,
      g: pixels[i + 1].to_int().to_double() / 255.0,
      b: pixels[i + 2].to_int().to_double() / 255.0,
    }
    let v = self.sample(rgb, mode)
    out[i] = quantize(v.r)
    out[i + 1] = quantize(v.g)
    out[i + 2] = quantize(v.b)
    if stride == 4 {
      out[i + 3] = pixels[i + 3]
    }
  }
  Bytes::from_fixedarray(out)
}

///|
fn quantize(v : Double) -> Byte {
  if v <= 0.0 {
    b'\x00'
  } else if v >= 1.0 {
    b'\xff'
  } else {
    (v * 255.0 + 0.5).to_int().to_byte()
  }
}
