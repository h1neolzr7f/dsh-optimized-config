---
name: visual-inspect
description: 图像、截图与 PDF 检查工作流——read_image 直读图片、OCR 批量提文字、Playwright 截网页，以及 Pillow/OpenCV/PyMuPDF/ffmpeg 常用预处理。
whenToUse: 需要查看图片/图表/UI 渲染效果、从截图或 PDF 提取文字、核对网页布局或抽帧检查视频时。
---

# 视觉检查与媒体处理

## 三条路径（按场景选）

| 场景 | 推荐方式 |
|---|---|
| 看懂图片语义（颜色 / 布局 / 图表 / UI） | 直接用原生 **`read_image`**（前提：当前模型配置了 `input: [text, image]`） |
| 批量从截图或扫描 PDF 提取文字 | 本地 OCR（如 RapidOCR / PaddleOCR / Tesseract）省 token |
| 检查网页真实渲染 | 无头浏览器截图后再看图或 OCR |

### `read_image` 常见踩坑

DSH 声明多模态输入能力的配置字段是 **`input`**（不是 `inputModalities`，写错会被静默忽略）：

```yaml
- id: deepseek/deepseek-v4.1-flash
  input: [text, image]
```

如果遇到 `model "..." does not declare image input`，先检查 `cordis.patch.yml` 里对应模型的 `input` 字段。

## 图片预处理（提高 OCR / 识别准确率）

```python
from PIL import Image
im = Image.open("in.png")
im.crop((0, 0, 800, 600)).resize((1600, 1200)).save("crop.png")
im.convert("L").save("gray.png")
```

## PDF 提取

```python
import fitz  # PyMuPDF
doc = fitz.open("in.pdf")
print(len(doc), "页")
print(doc[0].get_text())                    # 有文字层直接抽
doc[0].get_pixmap(dpi=150).save("p1.png")   # 扫描版转图片后读图/OCR
```

## 视频 / 音频快速检查

```bash
ffprobe -v error -show_entries format=duration,size -of default=nw=1 in.mp4
ffmpeg -ss 00:00:05 -i in.mp4 -frames:v 1 frame.png
```

## 汇报要求

从图像/OCR 读出的关键信息注明来源文件和提取方式；涉及关键数字或代码时提醒人工复核。
