# Tool Setup

The scripts are pure standard-library Python (no `pip install` needed), and
shell out to three command-line tools plus a Whisper model. Exact binaries are
resolved at runtime via environment variables first, then `PATH`.

## 0. Python

Any Python 3.8+ works. On Windows:

```powershell
winget install Python.Python.3.12
```

Verify with `python --version`.

## 1. yt-dlp

```powershell
winget install yt-dlp.yt-dlp
```

Or download the standalone binary from
<https://github.com/yt-dlp/yt-dlp/releases>.

## 2. ffmpeg

```powershell
winget install yt-dlp.FFmpeg
```

Or download a build from <https://ffmpeg.org/download.html>.

## 3. whisper.cpp

Download `whisper-cli` from
<https://github.com/ggml-org/whisper.cpp/releases>, and a ggml model from
<https://huggingface.co/ggerganov/whisper.cpp/tree/main>.

For good Chinese results, `ggml-medium-q5_0.bin` is a sensible default.

> **Tip (China):** Hugging Face may be unreachable directly — use the mirror
> `hf-mirror.com` instead (e.g. `https://hf-mirror.com/ggerganov/whisper.cpp`).

## 4. Point the skill at them

Either add the binaries to your `PATH`, or set the environment variables below
to their full paths (on Windows via **Settings → System → Environment
Variables**, so every Claude Code session sees them):

| Variable | Example |
| --- | --- |
| `YTDLP` | `C:\path\to\yt-dlp.exe` |
| `FFMPEG` | `C:\path\to\ffmpeg.exe` |
| `WHISPER_CLI` | `C:\path\to\whisper-cli.exe` |
| `WHISPER_MODEL` | `C:\path\to\ggml-medium-q5_0.bin` |

`WHISPER_MODEL` is required for the transcription fallback; the others fall
back to the `PATH` lookup if left unset.
