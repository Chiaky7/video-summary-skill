<#
.SYNOPSIS
    Install the video-summary skill into Claude Code's skills directory.

.DESCRIPTION
    Copies SKILL.md, scripts/ and references/ into ~\.claude\skills\video-summary\
    so that Claude Code can invoke the skill in any session.

.PARAMETER Target
    Destination skill directory. Defaults to $HOME\.claude\skills\video-summary.

.EXAMPLE
    .\install.ps1
#>

param([string]$Target = "")

$root = Split-Path -Parent $PSScriptRoot
if (-not (Test-Path (Join-Path $root "SKILL.md"))) {
    throw "SKILL.md not found. Run this script from within the repository."
}

if (-not $Target) { $Target = Join-Path $HOME ".claude\skills\video-summary" }

New-Item -ItemType Directory -Force -Path $Target | Out-Null
Copy-Item (Join-Path $root "SKILL.md") $Target -Force

foreach ($dir in @("scripts", "references")) {
    $src = Join-Path $root $dir
    if (Test-Path $src) {
        Copy-Item $src (Join-Path $Target $dir) -Recurse -Force
    }
}

Write-Host "Installed video-summary skill to $Target"
Write-Host "Make sure YTDLP / FFMPEG / WHISPER_CLI / WHISPER_MODEL are set (see references/setup.md)."
