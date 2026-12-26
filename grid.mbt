///|
// Store interleaved RGB doubles without retaining one object per lattice point.
// Allocate at most 96 KiB of channel data at a time, even for a 256^3 header.
const BLOCK_ROWS : Int32 = 4096

///|
priv struct Grid {
  blocks : Array[FixedArray[Double]]
  mut count : Int32
}

///|
fn Grid::push(self : Grid, rgb : Rgb, total : Int32) -> Unit {
  let slot = self.count % BLOCK_ROWS
  if slot == 0 {
    let rows = BLOCK_ROWS.min(total - self.count)
    self.blocks.push(FixedArray::make(3 * rows, 0.0))
  }
  let block = self.blocks[self.count / BLOCK_ROWS]
  let i = 3 * slot
  block[i] = rgb.r
  block[i + 1] = rgb.g
  block[i + 2] = rgb.b
  self.count += 1
}

///|
#alias("_[_]")
fn Grid::get(self : Grid, index : Int32) -> Rgb {
  let block = self.blocks[index / BLOCK_ROWS]
  let i = 3 * (index % BLOCK_ROWS)
  { r: block[i], g: block[i + 1], b: block[i + 2], }
}
