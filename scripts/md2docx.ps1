<#
.SYNOPSIS
    Convert a Markdown file to a .docx using only the .NET ZIP API — no Word, no pandoc.

.DESCRIPTION
    Parses a subset of Markdown (# / ## / ### headings, "- " bullets, **bold**)
    and emits a minimal Office Open XML document. Suitable for the summary
    files produced by the video-summary skill.

.PARAMETER Markdown
    Path to the input Markdown file.

.PARAMETER OutDocx
    Path to the output .docx file (overwritten if it exists).

.EXAMPLE
    .\md2docx.ps1 -Markdown "summary.md" -OutDocx "summary.docx"
#>

param(
    [Parameter(Mandatory = $true)][string]$Markdown,
    [Parameter(Mandatory = $true)][string]$OutDocx
)

Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem

function Escape-Xml([string]$s) {
    if ($null -eq $s) { return "" }
    return $s.Replace('&', '&amp;').Replace('<', '&lt;').Replace('>', '&gt;').Replace('"', '&quot;').Replace("'", '&apos;')
}

function New-Run([string]$t, [int]$size, [bool]$b) {
    $esc = Escape-Xml $t
    if ($esc -eq "") { return "" }
    $rpr = '<w:rPr><w:rFonts w:ascii="Calibri" w:hAnsi="Calibri" w:eastAsia="宋体"/>'
    if ($b) { $rpr += '<w:b/>' }
    $rpr += '<w:sz w:val="' + $size + '"/><w:szCs w:val="' + $size + '"/>'
    $rpr += '</w:rPr>'
    return '<w:r>' + $rpr + '<w:t xml:space="preserve">' + $esc + '</w:t></w:r>'
}

function New-Paragraph([string]$text, [int]$size, [bool]$bold, [bool]$bullet, [bool]$heading) {
    $pPr = '<w:pPr>'
    if ($heading) { $pPr += '<w:spacing w:before="240" w:after="120"/>' }
    else { $pPr += '<w:spacing w:after="120"/>' }
    $pPr += '</w:pPr>'
    $runs = ''
    if ($bullet) { $runs += New-Run ('•  ') $size $true }
    $parts = $text -split '\*\*'
    for ($i = 0; $i -lt $parts.Count; $i++) {
        $isBold = ($i % 2 -eq 1)
        $runs += New-Run $parts[$i] $size ($bold -or $isBold)
    }
    return '<w:p>' + $pPr + $runs + '</w:p>'
}

$lines = [System.IO.File]::ReadAllLines($Markdown, [System.Text.Encoding]::UTF8)
$body = ''
foreach ($line in $lines) {
    if ($line -match '^###\s+(.*)')     { $body += New-Paragraph $matches[1] 24 $true $false $true }
    elseif ($line -match '^##\s+(.*)')  { $body += New-Paragraph $matches[1] 28 $true $false $true }
    elseif ($line -match '^#\s+(.*)')   { $body += New-Paragraph $matches[1] 32 $true $false $true }
    elseif ($line -match '^-\s+(.*)')   { $body += New-Paragraph $matches[1] 22 $false $true $false }
    elseif ($line.Trim() -eq '')        { continue }
    else                                { $body += New-Paragraph $line 22 $false $false $false }
}

$docXml = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>' +
    '<w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main"><w:body>' +
    $body +
    '<w:sectPr><w:pgSz w:w="11906" w:h="16838"/><w:pgMar w:top="1440" w:right="1440" w:bottom="1440" w:left="1440"/></w:sectPr>' +
    '</w:body></w:document>'

$contentTypes = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?><Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/><Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/></Types>'

$rels = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?><Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="word/document.xml"/></Relationships>'

$enc = New-Object System.Text.UTF8Encoding($false)

if (Test-Path $OutDocx) { Remove-Item $OutDocx -Force }
$zip = [System.IO.Compression.ZipFile]::Open($OutDocx, [System.IO.Compression.ZipArchiveMode]::Create)

function Add-Entry($zip, $name, $content, $enc) {
    $entry = $zip.CreateEntry($name)
    $stream = $entry.Open()
    $bytes = $enc.GetBytes($content)
    $stream.Write($bytes, 0, $bytes.Length)
    $stream.Close()
}

Add-Entry $zip '[Content_Types].xml' $contentTypes $enc
Add-Entry $zip '_rels/.rels' $rels $enc
Add-Entry $zip 'word/document.xml' $docXml $enc

$zip.Dispose()
Write-Output ('created: ' + $OutDocx + ' (' + (Get-Item $OutDocx).Length + ' bytes)')
