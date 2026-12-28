<div align="center">

# 🎬 video-summary-skill

**一个 Claude Code 技能：把任意视频链接变成一份覆盖全部要点的结构化总结——优先抓字幕，无字幕则用本地 Whisper 转写兜底。**

[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![Python](https://img.shields.io/badge/Python-3.8%2B-3776ab.svg)](#)
[![Platform](https://img.shields.io/badge/Platform-Cross--platform-lightgrey.svg)](#)
[![Claude Code](https://img.shields.io/badge/Claude%20Code-Skill-8a5cf6.svg)](#)

[English](README.md) · [简体中文](README.zh-CN.md)

</div>

---

## 它能做什么

丢入一个 B 站 / YouTube / 任何 `yt-dlp` 支持的链接，Claude 就会输出整支视频
**逐点详尽的总结**，而不是两三句的梗概。流程遵循「字幕优先」：

1. 用 `yt-dlp` **抓取元数据**。
2. **优先用字幕**——包括 `yt-dlp` 看不到的 B 站 AI 字幕（走 B 站官方接口）。
3. **本地转写兜底**——下载音频，用 `ffmpeg` 转成 16 kHz 单声道，再用
   `whisper.cpp` 转写（全程本地）。
4. 按顺序**总结**完整文本，关键概念加粗。
5. **可选导出 Word**——用零依赖的 Python 脚本把 Markdown 渲染成 `.docx`。

## 特性

- ✅ 字幕优先、转写兜底——始终走最快可靠的路径
- ✅ 支持 B 站 AI 字幕（原生 `yt-dlp` 拿不到）
- ✅ 全程本地转写（`whisper.cpp`），内容不出本机
- ✅ 详尽总结，而非一句话概括
- ✅ 纯 Python 脚本（仅标准库，无需 `pip install`）
- ✅ 无需 Word 或 `pandoc` 的 Markdown → `.docx` 导出
- ✅ 跨平台：Windows、macOS、Linux

## 环境要求

| 工具 | 用途 | 版本 |
| --- | --- | --- |
| [Python](https://www.python.org) | 运行脚本 | 3.8+（仅标准库） |
| [yt-dlp](https://github.com/yt-dlp/yt-dlp) | 元数据 / 字幕 / 音频下载 | 任意较新版本 |
| [ffmpeg](https://ffmpeg.org) | 音频重采样为 16 kHz 单声道 WAV | 任意较新版本 |
| [whisper.cpp](https://github.com/ggml-org/whisper.cpp) | 本地语音转写（兜底） | + 一个 ggml 模型 |

分步安装说明（含 `winget` 一行命令）见 [`references/setup.md`](references/setup.md)。

## 安装

### 1. 把技能装进 Claude Code

```bash
git clone https://github.com/<你的账号>/video-summary-skill.git
cd video-summary-skill
python scripts/install.py
```

`install.py` 会把 `SKILL.md`、`scripts/` 和 `references/` 复制到
`~/.claude/skills/video-summary/`。

### 2. 告诉技能工具在哪

要么把二进制加入 `PATH`，要么导出它们的完整路径：

```bash
export YTDLP=/path/to/yt-dlp
export FFMPEG=/path/to/ffmpeg
export WHISPER_CLI=/path/to/whisper-cli
export WHISPER_MODEL=/path/to/ggml-medium-q5_0.bin
```

Windows（PowerShell）：

```powershell
$env:YTDLP         = "C:\path\to\yt-dlp.exe"
$env:FFMPEG        = "C:\path\to\ffmpeg.exe"
$env:WHISPER_CLI   = "C:\path\to\whisper-cli.exe"
$env:WHISPER_MODEL = "C:\path\to\ggml-medium-q5_0.bin"
```

### 3. 开始使用

启动 Claude Code，发送一个视频链接，例如：

> 帮我总结这个视频 https://www.bilibili.com/video/BVxxxx

触发词包括：*总结视频 / 视频总结 / 概括视频 / 这个视频讲了什么 / 分析视频 /
帮我看看这个视频*。

## 工作原理

```
                 ┌──────────────────────────────┐
   URL ─────────►│ 1. yt-dlp 元数据 (-J)        │
                 └──────────────┬───────────────┘
                                │
                    ┌───────────▼────────────┐
                    │ 2. 是否有字幕？          │
                    └───────┬────────┬───────┘
                       有 │        │ 无
              ┌─────────────▼───┐ ┌──▼───────────────────────────┐
              │ B 站接口 或      │ │ 3. bestaudio → 16 kHz WAV     │
              │ yt-dlp 字幕      │ │    → whisper.cpp -otxt        │
              └────────┬────────┘ └──┬────────────────────────────┘
                       └──────┬──────┘
                      ┌───────▼───────┐
                      │ transcript.txt │
                      └───────┬───────┘
                      ┌───────▼───────────────┐
                      │ 4. Claude 总结         │
                      │ 5.（可选）.docx        │
                      └───────────────────────┘
```

## 项目结构

```
video-summary-skill/
├── SKILL.md                 # Claude Code 技能定义
├── scripts/
│   ├── extract.py           # 字幕优先提取 + Whisper 兜底
│   ├── md2docx.py           # Markdown → .docx（无需 Word / pandoc）
│   └── install.py           # 安装技能到 ~/.claude/skills/
├── references/
│   └── setup.md             # 工具安装指南
├── README.md                # 英文文档
├── README.zh-CN.md          # 本文档
├── CHANGELOG.md
├── CONTRIBUTING.md
└── LICENSE
```

## 配置

| 变量 | 说明 |
| --- | --- |
| `YTDLP` | `yt-dlp` 可执行文件路径 |
| `FFMPEG` | `ffmpeg` 可执行文件路径 |
| `WHISPER_CLI` | `whisper-cli` 可执行文件路径 |
| `WHISPER_MODEL` | whisper.cpp 的 ggml 模型路径（兜底转写必填） |

以上变量未设置时都会回退到 `PATH` 查找，唯独 `WHISPER_MODEL` 没有合理默认值。

## 参与贡献

欢迎提交 Issue、PR 与功能建议，详见 [CONTRIBUTING.md](CONTRIBUTING.md)。

## 许可证

[MIT](LICENSE) © 2026 HY
