# MoonLUT 复现指南

适用于本目录的源码。0.1.1 的核心库使用同一实现，网页适配器、暖调表和补充回归测试为后续示例，未放进已发布的 0.1.1 包中。

## 快速核验

先安装稳定版 MoonBit 工具链、Node.js 22 或 24 和 Python 3。请在仓库根目录运行。

~~~sh
moon run cmd/main
moon run cmd/probe --target wasm -- examples/white-corner.cube 0.5 0.5 0.5
moon run cmd/probe --target wasm -- examples/swap.cube 0.1 0.2 0.7
~~~

第一张表在七个角点写入黑色，只在白角点写入白色。输入中灰时三线性插值为 0.125，四面体插值为 0.5。第二张表互换红蓝，两个算法都应输出约 (0.7, 0.2, 0.1)。

## 本机试色

~~~sh
python scripts/build_demo.py
node scripts/verify_web.mjs
~~~

打开生成的 `_build/MoonLUT.html`。页面不依赖服务器，浏览器只在本机读文件。选「白角测试表」并恢复测试图，默认取样点原图灰度为 128。两种输出分别为 32 和 128，Alpha 校验应为逐点一致。换「红蓝互换」观察色阶的红蓝互换，最大通道差值应为 0。可导入自己的单张三维 .cube、PNG/JPEG/WebP 并保存当前预览。只有更换色表时才重新解析，换图复用网格。

- 页面负责文件解码、Canvas 和输入尺寸限制。解析、插值、量化与透明度处理由 [MoonBit 适配器](../cmd/web/main.mbt) 调用主库。浏览器读出的 RGBA 与原文件的编码字节可能不同，透明度对照以输入 Canvas 字节为准。
- 页面限制单文件 32 MiB，图像长边最多 1,024 像素。网页的导出用于预览。超大色表应直接在核心库用 `parse_lines` 逐行供数，仍需整张网格的内存。
- 在临时文本文件里仅写入一行 `LUT_3D_SIZE 257` 并以 .cube 结尾，导入时应指明第 1 行、尺寸范围为 2..256，保留上一张有效表。也可通过命令行运行探针，错误应返回非零退出码。

## 边界和对照

~~~sh
moon fmt --check
moon check --deny-warn
moon test --target wasm-gc
moon test --target wasm
moon test --target js
python scripts/verify_large.py
python scripts/verify_ffmpeg.py
~~~

大表脚本按红轴最快的顺序，在 JS 目标实际生成并解析 130³ 和 256³ 的数据。不要把截断输入的 255 个尺寸测试误解为生成了全部尺寸的完整表。FFmpeg 脚本单独使用默认输入域的 5³ 非线性表，验证 4,096 个点。需可用的 FFmpeg 或 Python 包 imageio-ffmpeg。对照阈值为 2×10⁻⁶。

## 来源与边界

- [Adobe Cube LUT Specification 1.0](https://kono.phpage.fr/images/a/a1/Adobe-cube-lut-specification-1.0.pdf#page=9) 为文件格式和网格顺序的规范参考。未复制附录代码。核心库只处理单张三维表，未实现 1D、组合表或自动色彩管理。
- [moonbitlang/core](https://github.com/moonbitlang/core) 为工具链标准库，采用 [Apache-2.0](https://github.com/moonbitlang/core/blob/main/LICENSE)。[FFmpeg lut3d](https://ffmpeg.org/ffmpeg-filters.html#lut3d) 只在独立验证脚本中作外部对照，[许可随具体构建变化](https://ffmpeg.org/legal.html)，未链接或打包 FFmpeg。
- 白角、红蓝互换、暖调色表、页面色阶及所有数值测试数据均在本项目内构造。没有第三方图片。项目按 [MIT](../LICENSE) 开源，开发、示例、测试和文档使用 Codex 辅助。
