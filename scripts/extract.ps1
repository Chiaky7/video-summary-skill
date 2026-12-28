<#
.SYNOPSIS
    Extract a transcript from a video URL — subtitles first, Whisper transcription as fallback.

.DESCRIPTION
    Downloads video metadata with yt-dlp, prefers existing subtitles (including
    Bilibili's AI subtitles, which yt-dlp cannot see), and falls back to
    transcribing the audio with whisper.cpp when no subtitles exist.

    Writes two files into OutDir:
      - metadata.json   raw yt-dlp metadata (title, uploader, duration, ...)
      - transcript.txt  the extracted / transcribed plain text

.PARAMETER Url
    The video URL (Bilibili, YouTube, or any site yt-dlp supports).

.PARAMETER OutDir
    Directory to write results to. Defaults to a fresh directory under $env:TEMP.

.PARAMETER Language
    Subtitle / transcription language code. Defaults to "zh".

.PARAMETER Threads
    Whisper thread count. Defaults to 16.

.EXAMPLE
    .\extract.ps1 -Url "https://www.bilibili.com/video/BVxxxx" -OutDir "$env:TEMP\vs"
#>

[CmdletBinding()]
param(
    [Parameter(Mandatory = $true, Position = 0)][string]$Url,
    [string]$OutDir = "",
    [string]$Language = "zh",
    [int]$Threads = 16
)

$ErrorActionPreference = "Stop"

function Resolve-Tool {
    param([string]$EnvName, [string]$Command)
    $fromEnv = [Environment]::GetEnvironmentVariable($EnvName)
    if ($fromEnv -and (Test-Path $fromEnv)) { return $fromEnv }
    $cmd = Get-Command $Command -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }
    throw "Tool not found: $Command. Add it to PATH or set `$$EnvName` to its full path."
}

# Strips timing/header lines from WebVTT or SRT and joins the remaining text.
function Clean-Vtt {
    param([string]$Raw)
    $out = New-Object System.Collections.Generic.List[string]
    foreach ($line in ($Raw -split "`r?`n")) {
        $t = $line.Trim()
        if ($t -eq '') { continue }
        if ($t -match '^WEBVTT') { continue }
        if ($t -match '^(Kind|Language|NOTE):') { continue }
        if ($t -match '^\d+$') { continue }              # SRT cue index
        if ($t -match '^\d{2}:\d{2}') { continue }       # VTT/SRT timing line
        $c = $t -replace '<[^>]+>', ''
        $c = $c -replace '&amp;', '&' -replace '&lt;', '<' -replace '&gt;', '>'
        if ($c) { $out.Add($c) }
    }
    return ($out -join "`n")
}

$ytdlp   = Resolve-Tool "YTDLP"        "yt-dlp"
$ffmpeg  = Resolve-Tool "FFMPEG"       "ffmpeg"
$whisper = Resolve-Tool "WHISPER_CLI"  "whisper-cli"
$model   = [Environment]::GetEnvironmentVariable("WHISPER_MODEL")
if (-not $model -or -not (Test-Path $model)) {
    throw "WHISPER_MODEL must point to a whisper.cpp ggml model file (e.g. ggml-medium-q5_0.bin)."
}

if (-not $OutDir) { $OutDir = Join-Path $env:TEMP ("video-summary-" + [Guid]::NewGuid().ToString("N").Substring(0, 8)) }
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null

Write-Host "== video-summary extract =="
Write-Host "URL : $Url"
Write-Host "Out : $OutDir"

# 1. Metadata ----------------------------------------------------------------
$metaPath = Join-Path $OutDir "metadata.json"
& $ytdlp -J --skip-download --no-warnings $Url 2>$null | Out-File $metaPath -Encoding utf8
if (-not (Test-Path $metaPath) -or (Get-Item $metaPath).Length -eq 0) { throw "yt-dlp failed to fetch metadata for $Url" }
$meta = Get-Content $metaPath -Raw -Encoding UTF8 | ConvertFrom-Json

# 2. Subtitles (preferred) ----------------------------------------------------
$transcript = $null

# 2a. Bilibili AI subtitles (yt-dlp cannot see them)
if ($Url -match 'bilibili\.com|b23\.tv') {
    $bvid = $null
    if ($meta.webpage_url_basename -and $meta.webpage_url_basename -match '^BV[0-9A-Za-z]+$') { $bvid = $meta.webpage_url_basename }
    if (-not $bvid -and $Url -match '(BV[0-9A-Za-z]+)') { $bvid = $Matches[1] }
    if ($bvid) {
        try {
            $hdrs = @{ "User-Agent" = "Mozilla/5.0 (Windows NT 10.0; Win64; x64)"; "Referer" = "https://www.bilibili.com" }
            $view = Invoke-RestMethod "https://api.bilibili.com/x/web-interface/view?bvid=$bvid" -Headers $hdrs
            $cid = $view.data.cid
            if ($cid) {
                $player = Invoke-RestMethod "https://api.bilibili.com/x/player/v2?bvid=$bvid&cid=$cid" -Headers $hdrs
                $subs = $player.data.subtitle.subtitles
                if ($subs) {
                    $sub = $subs | Where-Object { $_.lan -like "$Language*" } | Select-Object -First 1
                    if (-not $sub) { $sub = $subs[0] }
                    $subUrl = $sub.subtitle_url
                    if ($subUrl -like '//*') { $subUrl = "https:$subUrl" }
                    $body = Invoke-RestMethod $subUrl -Headers $hdrs
                    $transcript = ($body.body | ForEach-Object { $_.content }) -join "`n"
                    Write-Host "Subtitles: Bilibili AI subtitle ($($sub.lan))"
                }
            }
        } catch { Write-Host "Bilibili subtitle lookup failed: $_" }
    }
}

# 2b. Standard subtitles via yt-dlp
if (-not $transcript) {
    $subPattern = Join-Path $OutDir "sub"
    & $ytdlp --skip-download --write-auto-subs --write-subs --sub-langs $Language --sub-format "vtt/best" -o "$subPattern.%(ext)s" --no-warnings $Url 2>$null
    $subFile = Get-ChildItem $OutDir -File | Where-Object { $_.Name -like "sub.*.vtt" -or $_.Name -like "sub.*.srt" } | Select-Object -First 1
    if ($subFile) {
        $transcript = Clean-Vtt (Get-Content $subFile.FullName -Raw -Encoding UTF8)
        Write-Host "Subtitles: $($subFile.Name)"
    }
}

# 3. Whisper transcription fallback ------------------------------------------
if (-not $transcript) {
    Write-Host "No subtitles found - transcribing audio with whisper.cpp ..."
    $work = Join-Path $OutDir "audio"
    New-Item -ItemType Directory -Force -Path $work | Out-Null
    & $ytdlp -q -f "bestaudio" -o (Join-Path $work "audio.%(ext)s") --no-playlist --no-warnings $Url 2>$null
    $audio = Get-ChildItem $work -File | Where-Object { $_.Name -like "audio.*" } | Select-Object -First 1
    if (-not $audio) { throw "Failed to download audio." }
    $wav = Join-Path $work "audio16.wav"
    & $ffmpeg -loglevel error -y -i $audio.FullName -ar 16000 -ac 1 -c:a pcm_s16le $wav
    if ($LASTEXITCODE -ne 0) { throw "ffmpeg failed to convert audio." }
    $outBase = Join-Path $work "transcript"
    & $whisper -m $model -f $wav -l $Language -nt -otxt -of $outBase -t $Threads 1>$null
    $txt = "$outBase.txt"
    if (-not (Test-Path $txt)) { throw "whisper-cli failed to produce a transcript." }
    $transcript = Get-Content $txt -Raw -Encoding UTF8
    Write-Host "Transcription complete."
}

# 4. Write transcript --------------------------------------------------------
$transcript | Set-Content -Path (Join-Path $OutDir "transcript.txt") -Encoding utf8
Write-Host "Done - transcript.txt written to $OutDir"
