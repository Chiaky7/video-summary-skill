# Contributing

Thanks for your interest in contributing to `video-summary-skill`! Bug reports,
feature requests, and pull requests are all welcome.

## Getting started

1. Fork the repository and clone your fork.
2. Create a feature branch from `main`.
3. Make your change.
4. Verify it runs under Windows PowerShell 5.1+.
5. Open a pull request with a clear title and description.

## Guidelines

- Keep `SKILL.md` deterministic and machine-readable; it is consumed by Claude Code.
- Prefer dependency-free Python scripts (standard library only, no third-party packages).
- Preserve the "subtitles first, transcription fallback" behavior.
- Add or update `CHANGELOG.md` under an `Unreleased` heading.
- Follow the existing code style: snake_case functions, `argparse` CLIs, PEP 8.

## Reporting issues

To help us reproduce a problem, please include:

- The exact versions of `yt-dlp`, `ffmpeg`, and `whisper.cpp` in use.
- The video URL, if it is public.
- The full error output from `scripts/extract.ps1`.
