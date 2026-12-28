<div align="center">

# 🎬 video-summary-skill

**A Claude Code skill that turns any video link into a thorough, structured summary — subtitles first, local Whisper transcription as fallback.**

[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![Python](https://img.shields.io/badge/Python-3.8%2B-3776ab.svg)](#)
[![Platform](https://img.shields.io/badge/Platform-Cross--platform-lightgrey.svg)](#)
[![Claude Code](https://img.shields.io/badge/Claude%20Code-Skill-8a5cf6.svg)](#)

[English](README.md) · [简体中文](README.zh-CN.md)

</div>

---

## What it does

Drop in a Bilibili / YouTube / any-`yt-dlp`-supported URL and Claude produces a
**detailed, point-by-point summary** of the whole video — not a two-sentence
blurb. It follows a subtitle-first pipeline:

1. **Fetch metadata** with `yt-dlp`.
2. **Prefer subtitles** — including Bilibili's AI subtitles, which `yt-dlp`
   cannot see, via the official Bilibili API.
3. **Fall back to local transcription** — download the audio, resample to
   16 kHz mono with `ffmpeg`, and transcribe with `whisper.cpp` (fully local).
4. **Summarize** the full transcript in order, bolding key concepts.
5. **Optional Word export** — render the markdown summary to a `.docx` with a
   dependency-free Python script.

## Features

- ✅ Subtitle-first, transcription-second — always the fastest reliable path
- ✅ Bilibili AI-subtitle support (missing from vanilla `yt-dlp`)
- ✅ Fully local transcription via `whisper.cpp` — nothing leaves your machine
- ✅ Detailed summaries, not one-liners
- ✅ Pure-Python scripts (standard library only — no `pip install` needed)
- ✅ Markdown → `.docx` export without Word or `pandoc`
- ✅ Cross-platform: Windows, macOS and Linux

## Requirements

| Tool | Purpose | Version |
| --- | --- | --- |
| [Python](https://www.python.org) | Runs the scripts | 3.8+ (stdlib only) |
| [yt-dlp](https://github.com/yt-dlp/yt-dlp) | Metadata / subtitles / audio download | any recent |
| [ffmpeg](https://ffmpeg.org) | Audio resampling to 16 kHz mono WAV | any recent |
| [whisper.cpp](https://github.com/ggml-org/whisper.cpp) | Local speech-to-text (fallback) | + a ggml model |

See [`references/setup.md`](references/setup.md) for step-by-step installation,
including `winget` one-liners.

## Installation

### 1. Install the skill into Claude Code

```bash
git clone https://github.com/<your-account>/video-summary-skill.git
cd video-summary-skill
python scripts/install.py
```

`install.py` copies `SKILL.md`, `scripts/` and `references/` into
`~/.claude/skills/video-summary/`.

### 2. Point the skill at your tools

Either add the binaries to your `PATH`, or export their full paths:

```bash
export YTDLP=/path/to/yt-dlp
export FFMPEG=/path/to/ffmpeg
export WHISPER_CLI=/path/to/whisper-cli
export WHISPER_MODEL=/path/to/ggml-medium-q5_0.bin
```

On Windows (PowerShell):

```powershell
$env:YTDLP         = "C:\path\to\yt-dlp.exe"
$env:FFMPEG        = "C:\path\to\ffmpeg.exe"
$env:WHISPER_CLI   = "C:\path\to\whisper-cli.exe"
$env:WHISPER_MODEL = "C:\path\to\ggml-medium-q5_0.bin"
```

### 3. Use it

Start Claude Code and send a video link, for example:

> 帮我总结这个视频 https://www.bilibili.com/video/BVxxxx

Trigger phrases include: *总结视频 / 视频总结 / 概括视频 / 这个视频讲了什么 / 分析视频 /
帮我看看这个视频*.

## How it works

```
                 ┌──────────────────────────────┐
   URL ─────────►│ 1. yt-dlp metadata (-J)      │
                 └──────────────┬───────────────┘
                                │
                    ┌───────────▼────────────┐
                    │ 2. Subtitles available? │
                    └───────┬────────┬───────┘
                        yes │        │ no
              ┌─────────────▼───┐ ┌──▼───────────────────────────┐
              │ Bilibili API or │ │ 3. bestaudio → 16 kHz WAV     │
              │ yt-dlp subtitles│ │    → whisper.cpp -otxt        │
              └────────┬────────┘ └──┬────────────────────────────┘
                       └──────┬──────┘
                      ┌───────▼───────┐
                      │ transcript.txt │
                      └───────┬───────┘
                      ┌───────▼───────────────┐
                      │ 4. Claude summarizes   │
                      │ 5. (optional) .docx    │
                      └───────────────────────┘
```

## Project structure

```
video-summary-skill/
├── SKILL.md                 # Claude Code skill definition
├── scripts/
│   ├── extract.py           # subtitle-first extraction + Whisper fallback
│   ├── md2docx.py           # markdown → .docx (no Word / pandoc)
│   └── install.py           # installs the skill into ~/.claude/skills/
├── references/
│   └── setup.md             # tool installation guide
├── README.md                # this file
├── README.zh-CN.md          # 中文文档
├── CHANGELOG.md
├── CONTRIBUTING.md
└── LICENSE
```

## Configuration

| Variable | Description |
| --- | --- |
| `YTDLP` | Path to the `yt-dlp` executable |
| `FFMPEG` | Path to the `ffmpeg` executable |
| `WHISPER_CLI` | Path to the `whisper-cli` executable |
| `WHISPER_MODEL` | Path to a whisper.cpp ggml model (required for the fallback) |

All of these fall back to a `PATH` lookup when left unset, except
`WHISPER_MODEL`, which has no meaningful default.

## Contributing

Issues, pull requests and feature requests are welcome. See
[CONTRIBUTING.md](CONTRIBUTING.md).

## License

[MIT](LICENSE) © 2026 HY
