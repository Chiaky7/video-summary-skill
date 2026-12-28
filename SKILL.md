---
name: video-summary
description: 视频内容总结。当用户发送视频链接（B站/YouTube等）并要求总结、概括、分析视频内容时使用。优先抓字幕，无字幕则用 whisper.cpp 转写音频，输出覆盖全部要点的详细总结（不要过度精简），可按需写入 Word 文档。触发词：总结视频、视频总结、概括视频、这个视频讲了什么、分析视频、帮我看看这个视频。
---

# 视频内容总结

把用户发来的视频链接总结成一份**覆盖全部要点的详细概括**，不要只给两三句。

## 依赖工具

脚本为纯标准库 Python（零 pip 依赖），配合三个命令行工具。路径通过环境变量配置，未设置时回退到 PATH 中的同名命令：

| 工具 | 环境变量 | 用途 |
| --- | --- | --- |
| Python | — | 运行脚本（3.8+，标准库即可） |
| yt-dlp | `YTDLP` | 抓元数据 / 字幕 / 音频 |
| ffmpeg | `FFMPEG` | 音频转 16kHz 单声道 WAV |
| whisper-cli | `WHISPER_CLI` | 无字幕时本地转写 |
| whisper 模型 | `WHISPER_MODEL` | ggml 模型文件路径（转写兜底必填） |

安装方法见本 skill 目录下的 `references/setup.md`。

## 步骤

### 1. 提取转录文本

调用本 skill 的提取脚本（封装了「字幕优先 → whisper 兜底 → B站 AI 字幕查询」的完整流程）：

```powershell
python "$env:USERPROFILE\.claude\skills\video-summary\scripts\extract.py" "<视频url>" --language zh --out-dir "$env:TEMP\vs"
```

脚本在 `OutDir` 下生成两个文件，用 Read 工具读取：

- `metadata.json`：标题 / UP主 / 时长 / 播放量等原始元数据
- `transcript.txt`：字幕或转写的纯文本

### 2. 输出总结

根据 metadata + transcript 输出**覆盖全部要点的详细总结**：

- 视频信息（标题/UP主/时长/播放/日期）+ 一句话总结
- 按视频顺序的完整内容，关键概念用**加粗**标出
- **不要过度精简**（用户要求"尽量涉及所有内容，只是适当简化取舍"）
- 转写里的少量错别字（人名/英文术语/谐音梗），结合语境修正后再总结，不要照抄错误

### 3.（可选）写入 Word 文档

用户要求存成 Word 时，先写成 markdown（`#`/`##`/`###` 标题、`- ` 列表、`**加粗**`），再转换：

```powershell
python "$env:USERPROFILE\.claude\skills\video-summary\scripts\md2docx.py" "<md文件>" "<目标.docx>"
```

- 目标 docx 若被占用（用户正开着文件），改存新文件名并告知用户。

## 网络备注

- HuggingFace 直连可能不通，模型走国内镜像 `hf-mirror.com`。
- 访问 GitHub API 用 curl 时加 `--ssl-no-revoke`（TLS 撤销检查可能被墙）。
