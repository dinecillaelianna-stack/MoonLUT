///|
// Only the JS boundary checks host types. All color work stays in MoonBit.
extern "js" fn install(
  load : (String) -> Int32,
  apply : (Bytes, Bool) -> Bytes,
) -> Unit =
  #| (load, apply) => {
  #|   globalThis.MoonLUT = Object.freeze({
  #|     load(text) {
  #|       if (typeof text !== "string") throw new TypeError("Expected .cube text");
  #|       return load(text);
  #|     },
  #|     apply(pixels, tetrahedral) {
  #|       if (!(pixels instanceof Uint8Array || pixels instanceof Uint8ClampedArray))
  #|         throw new TypeError("Expected RGBA8 bytes");
  #|       if (typeof tetrahedral !== "boolean") throw new TypeError("Expected a boolean interpolation flag");
  #|       return apply(pixels, tetrahedral);
  #|     }
  #|   });
  #| }

///|
extern "js" fn report_error(message : String) -> Unit =
  #| message => { throw new Error(message); }

///|
fn main {
  // A failed load leaves the last valid table available for the current image.
  let mut current : @moonlut.Lut3D? = None
  fn load(text : String) -> Int32 {
    let lut = @moonlut.parse(text) catch {
      @moonlut.InvalidCube(line, reason) => {
        report_error("Line \{line}: \{reason}")
        return 0
      }
      _ => {
        report_error("Invalid .cube input")
        return 0
      }
    }
    current = Some(lut)
    lut.size
  }
  fn apply(pixels : Bytes, tetrahedral : Bool) -> Bytes {
    guard current is Some(lut) else {
      report_error("Load a .cube table first")
      return b""
    }
    let mode = if tetrahedral {
      @moonlut.Tetrahedral
    } else {
      @moonlut.Trilinear
    }
    lut.apply_rgba8(pixels, mode) catch {
      _ => {
        report_error("RGBA8 byte length must be a multiple of four")
        b""
      }
    }
  }
  install(load, apply)
}
