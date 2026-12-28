#!/usr/bin/env python3
"""Extract a transcript from a video URL — subtitles first, Whisper fallback.

Downloads video metadata with yt-dlp, prefers existing subtitles (including
Bilibili's AI subtitles, which yt-dlp cannot see), and falls back to
transcribing the audio with whisper.cpp when no subtitles exist.

Writes two files into the output directory:
  - metadata.json   raw yt-dlp metadata (title, uploader, duration, ...)
  - transcript.txt  the extracted / transcribed plain text

Usage:
    python extract.py <url> [--out-dir DIR] [--language zh] [--threads 16]
"""

import argparse
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import urllib.request

USER_AGENT = (
    "Mozilla/5.0 (Windows NT 10.0; Win64; x64) "
    "AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0 Safari/537.36"
)


def resolve_tool(env_name, command):
    """Return the path to a tool from an env var or PATH, or None."""
    path = os.environ.get(env_name)
    if path and os.path.isfile(path):
        return path
    return shutil.which(command)


def run(cmd, check=True):
    """Run a command and return the CompletedProcess."""
    return subprocess.run(
        cmd, capture_output=True, text=True,
        encoding="utf-8", errors="replace", check=check,
    )


def get_json(url, headers):
    req = urllib.request.Request(url, headers=headers)
    with urllib.request.urlopen(req, timeout=20) as resp:
        return json.loads(resp.read().decode("utf-8"))


def clean_timed_text(raw):
    """Strip WebVTT/SRT headers, cue numbers and timing lines; join the text."""
    out = []
    for line in raw.splitlines():
        t = line.strip()
        if not t:
            continue
        if t.startswith("WEBVTT"):
            continue
        if re.match(r"^(Kind|Language|NOTE):", t):
            continue
        if re.match(r"^\d+$", t):          # SRT cue index
            continue
        if re.match(r"^\d{2}:\d{2}", t):   # VTT/SRT timing line
            continue
        t = re.sub(r"<[^>]+>", "", t)
        t = (t.replace("&amp;", "&").replace("&lt;", "<")
              .replace("&gt;", ">").replace("&nbsp;", " "))
        if t:
            out.append(t)
    return "\n".join(out)


def fetch_bili_subtitle(url, meta, language):
    """Return Bilibili AI-subtitle text, or None if unavailable."""
    if not re.search(r"bilibili\.com|b23\.tv", url):
        return None

    bvid = None
    basename = meta.get("webpage_url_basename") or ""
    if re.match(r"^BV[0-9A-Za-z]+$", basename):
        bvid = basename
    else:
        m = re.search(r"(BV[0-9A-Za-z]+)", url)
        if m:
            bvid = m.group(1)
    if not bvid:
        return None

    headers = {"User-Agent": USER_AGENT, "Referer": "https://www.bilibili.com"}
    try:
        view = get_json(
            f"https://api.bilibili.com/x/web-interface/view?bvid={bvid}", headers)
        cid = (view.get("data") or {}).get("cid")
        if not cid:
            return None
        player = get_json(
            f"https://api.bilibili.com/x/player/v2?bvid={bvid}&cid={cid}", headers)
        subs = ((player.get("data") or {}).get("subtitle") or {}).get("subtitles") or []
        if not subs:
            return None
        sub = next((s for s in subs if (s.get("lan") or "").startswith(language)), None)
        if sub is None:
            sub = subs[0]
        sub_url = sub.get("subtitle_url") or ""
        if sub_url.startswith("//"):
            sub_url = "https:" + sub_url
        body = get_json(sub_url, headers)
        return "\n".join(item.get("content", "") for item in body.get("body", []))
    except Exception as exc:  # best-effort; fall through to yt-dlp / whisper
        print(f"Bilibili subtitle lookup failed: {exc}", file=sys.stderr)
        return None


def fetch_standard_subtitle(ytdlp, url, language, out_dir):
    """Try yt-dlp subtitle download; return cleaned text or None."""
    base = os.path.join(out_dir, "sub")
    run([ytdlp, "--skip-download", "--write-auto-subs", "--write-subs",
         "--sub-langs", language, "--sub-format", "vtt/best",
         "-o", base + ".%(ext)s", "--no-warnings", url], check=False)
    for name in sorted(os.listdir(out_dir)):
        if name.startswith("sub.") and name.endswith((".vtt", ".srt")):
            with open(os.path.join(out_dir, name), encoding="utf-8") as f:
                return clean_timed_text(f.read())
    return None


def transcribe_audio(ytdlp, ffmpeg, whisper, model, url, language, threads, out_dir):
    work = os.path.join(out_dir, "audio")
    os.makedirs(work, exist_ok=True)
    run([ytdlp, "-q", "-f", "bestaudio", "-o", os.path.join(work, "audio.%(ext)s"),
         "--no-playlist", "--no-warnings", url])
    audio = next((os.path.join(work, n) for n in sorted(os.listdir(work))
                  if n.startswith("audio.")), None)
    if not audio:
        raise RuntimeError("Failed to download audio.")
    wav = os.path.join(work, "audio16.wav")
    run([ffmpeg, "-loglevel", "error", "-y", "-i", audio,
         "-ar", "16000", "-ac", "1", "-c:a", "pcm_s16le", wav])
    out_base = os.path.join(work, "transcript")
    run([whisper, "-m", model, "-f", wav, "-l", language, "-nt", "-otxt",
         "-of", out_base, "-t", str(threads)])
    txt = out_base + ".txt"
    if not os.path.isfile(txt):
        raise RuntimeError("whisper-cli failed to produce a transcript.")
    with open(txt, encoding="utf-8") as f:
        return f.read()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("url", help="video URL (Bilibili, YouTube, ...)")
    parser.add_argument("--out-dir", default="",
                        help="output directory (default: a fresh temp dir)")
    parser.add_argument("--language", default="zh",
                        help="subtitle / transcription language code")
    parser.add_argument("--threads", type=int, default=16,
                        help="whisper thread count")
    args = parser.parse_args()

    ytdlp = resolve_tool("YTDLP", "yt-dlp")
    if not ytdlp:
        sys.exit("yt-dlp not found. Set YTDLP or add it to PATH.")
    ffmpeg = resolve_tool("FFMPEG", "ffmpeg")
    if not ffmpeg:
        sys.exit("ffmpeg not found. Set FFMPEG or add it to PATH.")

    out_dir = args.out_dir or tempfile.mkdtemp(prefix="video-summary-")
    os.makedirs(out_dir, exist_ok=True)

    print("== video-summary extract ==")
    print(f"URL : {args.url}")
    print(f"Out : {out_dir}")

    # 1. Metadata -------------------------------------------------------------
    meta_path = os.path.join(out_dir, "metadata.json")
    result = run([ytdlp, "-J", "--skip-download", "--no-warnings", args.url],
                 check=False)
    if result.returncode != 0 or not result.stdout.strip():
        sys.exit(f"yt-dlp failed to fetch metadata for {args.url}:\n{result.stderr}")
    with open(meta_path, "w", encoding="utf-8") as f:
        f.write(result.stdout)
    meta = json.loads(result.stdout)

    # 2. Subtitles (preferred) -------------------------------------------------
    transcript = fetch_bili_subtitle(args.url, meta, args.language)
    if transcript:
        print("Subtitles: Bilibili AI subtitle")
    if not transcript:
        transcript = fetch_standard_subtitle(ytdlp, args.url, args.language, out_dir)
        if transcript:
            print("Subtitles: yt-dlp")

    # 3. Whisper transcription fallback ----------------------------------------
    if not transcript:
        print("No subtitles found - transcribing audio with whisper.cpp ...")
        whisper = resolve_tool("WHISPER_CLI", "whisper-cli")
        if not whisper:
            sys.exit("No subtitles found and whisper-cli is not available. "
                     "Set WHISPER_CLI or add it to PATH.")
        model = os.environ.get("WHISPER_MODEL", "")
        if not model or not os.path.isfile(model):
            sys.exit("No subtitles found and WHISPER_MODEL is not set to a "
                     "valid whisper.cpp ggml model file.")
        transcript = transcribe_audio(ytdlp, ffmpeg, whisper, model, args.url,
                                      args.language, args.threads, out_dir)
        print("Transcription complete.")

    # 4. Write transcript ------------------------------------------------------
    transcript_path = os.path.join(out_dir, "transcript.txt")
    with open(transcript_path, "w", encoding="utf-8") as f:
        f.write(transcript)
    print(f"Done - transcript.txt written to {out_dir}")


if __name__ == "__main__":
    main()
