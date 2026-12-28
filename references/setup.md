# Tool Setup

The skill relies on three command-line tools plus a Whisper model. Any recent
version works; the exact binaries are resolved at runtime via environment
variables first, then `PATH`.

## 1. yt-dlp

```powershell
winget install yt-dlp.yt-dlp
```

Or download the standalone `yt-dlp.exe` from
<https://github.com/yt-dlp/yt-dlp/releases>.

## 2. ffmpeg

```powershell
winget install yt-dlp.FFmpeg
```

Or download a build from <https://ffmpeg.org/download.html>.

## 3. whisper.cpp

Download `whisper-cli.exe` from
<https://github.com/ggml-org/whisper.cpp/releases>, and a ggml model from
<https://huggingface.co/ggerganov/whisper.cpp/tree/main>.

For good Chinese results, `ggml-medium-q5_0.bin` is a sensible default.

> **Tip (China):** Hugging Face may be unreachable directly — use the mirror
> `hf-mirror.com` instead (e.g. `https://hf-mirror.com/ggerganov/whisper.cpp`).

## 4. Point the skill at them

Either add the binaries to your `PATH`, or set the environment variables below
to their full paths (via **Settings → System → Environment Variables**, so
every Claude Code session sees them):

| Variable | Example |
| --- | --- |
| `YTDLP` | `C:\path\to\yt-dlp.exe` |
| `FFMPEG` | `C:\path\to\ffmpeg.exe` |
| `WHISPER_CLI` | `C:\path\to\whisper-cli.exe` |
| `WHISPER_MODEL` | `C:\path\to\ggml-medium-q5_0.bin` |

`WHISPER_MODEL` is required for the transcription fallback; the others fall
back to the `PATH` lookup if left unset.
