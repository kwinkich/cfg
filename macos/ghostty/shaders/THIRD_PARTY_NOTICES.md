# Shader sources and license notices

These paths are relative to this directory. The licenses below apply to the indicated shaders, not to the rest of the dotfiles.

## MIT-licensed shaders

| Files | Upstream | Copyright |
| --- | --- | --- |
| `cursor/*.glsl` | [sahaj-b/cursor-shaders](https://github.com/sahaj-b/cursor-shaders/tree/main/ghostty) | Copyright (c) 2026 Sahaj Bhatt |
| `backgrounds/hyperspace.glsl` | [akiyosi/ghostty-hyperspace](https://github.com/akiyosi/ghostty-hyperspace) | Copyright (c) 2026 akiyosi |
| `effects/phosphors/*.glsl` | [yigitkonur/ghostty-crt-shaders](https://github.com/yigitkonur/ghostty-crt-shaders/tree/main/shaders) | Copyright (c) 2026 Yigit Konur |
| `effects/crt-shader-with-chromatic-aberration-glow-scanlines-dot-matrix.glsl` | [luiscarlospando/crt-shader-with-chromatic-aberration-glow-scanlines-dot-matrix](https://github.com/luiscarlospando/crt-shader-with-chromatic-aberration-glow-scanlines-dot-matrix) | Copyright (c) 2024 Luis Carlos Pando |
| `effects/vhs.glsl` | [Alex Brinsmead's gist](https://gist.github.com/abrinsmead/be7d2d2209d0dd3097000af369867927) | Copyright (c) 2026 Alex Brinsmead; the license is also in the file |

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.

## Creative Commons notices from the source files

| Files | Source and modifications | License stated in file |
| --- | --- | --- |
| `backgrounds/just-snow.glsl`, `backgrounds/just-stars.glsl` | Based on Andrew Baldwin's “Just snow”; Eli Saliman reimplemented the snow and adapted it into twinkling stars, as credited in the files. | [CC BY-NC-SA 3.0](https://creativecommons.org/licenses/by-nc-sa/3.0/) |
| `effects/retro-terminal.glsl`, `backgrounds/bettercrt.glsl`, `effects/bettercrt.glsl` | Based on [the original Shadertoy shader](https://www.shadertoy.com/view/WsVSzV); the retro variant tints the output, and April Hall's `bettercrt` variant removes the tint. | [CC BY-NC-SA 3.0](https://creativecommons.org/licenses/by-nc-sa/3.0/) |
| `backgrounds/matrix-hallway.glsl`, `effects/matrix-hallway.glsl` | Adapted from Reinder Nijhoff's [“Matrix rain”](https://www.shadertoy.com/view/ldjBW1). | [CC BY-NC-SA 4.0](https://creativecommons.org/licenses/by-nc-sa/4.0/) |

Several other shaders match files in [hackrdotsh/ghostty-shaders](https://github.com/hackrdotsh/ghostty-shaders), which does not declare a repository-wide license. Existing credits and source links are retained in the files. For files without an identified license, consult the original source before redistributing or reusing them separately.
