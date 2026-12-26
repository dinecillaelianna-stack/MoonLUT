# MoonLUT

在 MoonBit 中解析单个 3D `.cube` 调色表，按颜色或按像素批量采样。核心库只依赖 MoonBit 标准库，支持三线性插值和四面体插值。你可以用同一份色表比较两种算法，也可以检查调色后 RGBA 的透明度是否保留。

[离线试色与完整复现指南](docs/reproduce.md)　登录 GitHub，在 [Actions](https://github.com/dinecillaelianna-stack/MoonLUT/actions/workflows/ci.yml?query=branch%3Amain) 最近一次成功构建的 Artifacts 中下载 `MoonLUT-offline`，解压后打开 `MoonLUT.html`。也可在仓库根目录运行 `python scripts/build_demo.py` 后打开 `_build/MoonLUT.html`。导入图片与 .cube 即可对比两种插值的像素值和 Alpha。核心库仍不依赖浏览器。

## 先跑一个可以心算的例子

安装 [MoonBit 稳定版工具链](https://www.moonbitlang.com/download/)，在项目根目录执行以下命令。第一个示例使用内置数据，第二个从磁盘读取 UTF-8 文件。两个命令都不需要 FFmpeg。

```sh
moon run cmd/main
moon run cmd/probe --target wasm -- examples/white-corner.cube 0.5 0.5 0.5
```

```text
Grid: 2 x 2 x 2
Trilinear:   0.125 0.125 0.125
Tetrahedral: 0.5 0.5 0.5
```

这份 2³ 色表有七个黑色顶点，只有白色顶点的三个分量均为 1。三线性插值给白色顶点的权重是 `r × g × b`，在正中心等于 1/8。四面体插值给它的权重是三个分量的最小值，在正中心等于 1/2。这个例子能发现两条代码路径意外共用同一种算法的错误。

把路径换成自己的色表，最后三个参数依次为 R、G、B 浮点值。另一个示例会交换红蓝通道。输入 (0.1, 0.2, 0.7) 应得到约 (0.7, 0.2, 0.1)。

```sh
moon run cmd/probe --target wasm -- examples/swap.cube 0.1 0.2 0.7
```

命令只读文件，出错时返回非零退出码。使用 `--target wasm` 可让命令通过标准库的文件接口访问磁盘。核心库本身只接收文本和像素数据。

## 在代码中调用

在调用项目根目录运行以下命令，从 [Mooncakes](https://mooncakes.io/docs/dinecillaelianna-stack/moonlut@0.1.1) 安装。

```sh
moon add dinecillaelianna-stack/moonlut@0.1.1
```

再在调用方的 `moon.pkg` 中导入库。完整示例见 [cmd/main](cmd/main/main.mbt) 和 [cmd/probe](cmd/probe/main.mbt)。

```moonbit
import {
  "dinecillaelianna-stack/moonlut",
}
```

```moonbit
fn grade(text : String, pixels : Bytes) -> Bytes raise @moonlut.LutError {
  let lut = @moonlut.parse(text)
  let point = @moonlut.Rgb::{ r: 0.5, g: 0.5, b: 0.5 }
  let rgb = lut.sample(point, @moonlut.Tetrahedral)
  println("\{rgb.r} \{rgb.g} \{rgb.b}")
  lut.apply_rgba8(pixels, @moonlut.Tetrahedral)
}
```

解析一次即可复用同一张表。公开接口的精确类型见 [pkg.generated.mbti](pkg.generated.mbti)。

| 接口 | 输入和行为 |
|---|---|
| `parse` | 接受整份文本，返回含尺寸、可选标题和输入域的只读色表 |
| `parse_lines` | 逐行读取 `Iter[StringView]`，每次提供一行，保留空行以便定位错误 |
| `sample` | 输入一个浮点 RGB 和插值方式，返回未裁剪的浮点 RGB |
| `map_rgb` | 输入浮点 RGB 序列，返回新数组 |
| `apply_rgb8` | 输入连续 RGB 字节，三个字节一像素，返回新字节串 |
| `apply_rgba8` | 输入连续的非预乘 RGBA 字节，逐字节保留 alpha |

## 格式与数值约定

### Cube 1.0 三维尺寸范围

从 0.1.1 起，单张 3D 表的 `LUT_3D_SIZE N` 支持 **2 到 256 的所有整数**，含两端。这覆盖了 [Adobe Cube LUT Specification 1.0 第 7.1 和 7.2 节](https://kono.phpage.fr/images/a/a1/Adobe-cube-lut-specification-1.0.pdf#page=9) 的三维尺寸范围。0.1.0 的上限为 129。每张表恰好需要 N³ 行数据，按 `r + N × g + N² × b` 排列，红轴变化最快。尺寸 1、257、缺行和多行均报错。

256³ 表有 16,777,216 个采样点。每点保存三个双精度数，仅通道数据就需要 384 MiB，实际峰值还包括输入文本和运行时开销。网格按需分块，每块最多 4,096 个点。仅提供尺寸声明不会分配整张表。

已有整份字符串时用 `parse(text)`，支持 LF、CRLF 和 CR。上游可以逐行供数时用 `parse_lines(lines)`，避免生成完整输入字符串。每个元素对应一个逻辑行，不能把任意长度的数据块直接当作行。两种接口都会在内存中保留整张网格供随机采样。处理外部文件时请按运行环境限制输入大小，并预留足够内存。

### 支持的字段和插值行为

- `TITLE`、`DOMAIN_MIN`、`DOMAIN_MAX` 可选。所有头字段应在数据前且各出现至多一次。支持 UTF-8 BOM、常用换行、空格、制表符、注释、行尾注释和科学计数法。各数值必须有限，绝对值不超过 1e37。
- 默认输入域为各通道 [0, 1]。每个下界必须严格小于对应上界。先按各自范围归一化，再把越界输入夹到最近端点。API 对 NaN 输入使用该通道下界。命令行要求有限数。
- 三线性插值沿三条轴混合八个角点。四面体插值按局部小数坐标的降序选择路径，四个权重为 `1−s, s−t, t−u, u`，其中 `s ≥ t ≥ u`。最大端点使用最后一格及权重 1。
- 8 位输入先除以 255。8 位输出裁剪到 [0, 1] 后乘 255，按半入方式取整。浮点接口保留负数和大于 1 的表值。调用方负责图像解码、颜色空间转换和预乘 alpha 处理。
- 遇到 1D 表、混合表、Resolve 的 `LUT_3D_INPUT_RANGE`、非法数值或行数不符，返回 `InvalidCube(行号, 原因)`。缺行时指向文件末尾的下一行。字节数无法组成完整像素时返回 `InvalidBuffer(字节数, 每像素字节数)`。

## 复现测试

```sh
moon fmt --check
moon check --deny-warn
moon build
moon test --target wasm-gc
moon test --target wasm
moon test --target js
python scripts/verify_ffmpeg.py
python scripts/verify_large.py
```

JS 目标需要 Node.js。单元测试用截断输入逐个检查全部 255 种合法尺寸的行数诊断，并验证跨块采样。大表测试另用 Python 3、Node.js 和 MoonBit 工具链，在临时工作区用当前源码生成完整的 130³ 和 256³ 文本色表。每张表解析一次，在八个角点和两个内部点分别检查三线性及四面体插值。输入用了非线性阶跃，两个算法在内部点的预期值不同。可运行 `python scripts/verify_large.py 17` 做小规模检查。

`verify_ffmpeg.py` 单独使用 Python 3 和带 `lut3d` 滤镜的 FFmpeg，支持 PATH 中的程序和 `imageio-ffmpeg`。验证器在临时目录生成一张非对称 5³ 色表，将 4096 个不同 RGB 点分别交给两条 MoonBit 插值路径和 FFmpeg 的同名算法。采用 32 位浮点分平面 GBR，禁用 CPU 优化路径，每个通道的绝对误差阈值为 2e-6。该对照仅覆盖默认输入域。自定义范围、边界条件、非法输入、字节量化和透明度由独立单元测试覆盖。

## 实现与许可

本项目采用 [MIT](LICENSE) 许可证。由开发者使用 Codex 辅助编写和测试。格式和网格顺序参考 [Adobe Cube LUT Specification 1.0](https://kono.phpage.fr/images/a/a1/Adobe-cube-lut-specification-1.0.pdf) 第 5、7、8 节。仿射测试依据附录 A.4 的关系式构造。三份示例色表和非线性对照数据均由本项目生成。[FFmpeg lut3d](https://ffmpeg.org/ffmpeg-filters.html#lut3d) 仅作为外部对照程序，仓库不含该程序的源码或二进制文件。
