param(
    [Parameter(Mandatory = $false)]
    [string]$SvgDir = ".\\annotated_svg",

    [Parameter(Mandatory = $false)]
    [string]$OutDir = ".\\annotated_png",

    [Parameter(Mandatory = $false)]
    [string]$InkscapePath
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

function Resolve-AbsolutePath {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Path,
        [Parameter(Mandatory = $true)]
        [string]$BaseDir
    )

    $rawPath = $Path
    if (-not [System.IO.Path]::IsPathRooted($rawPath)) {
        $rawPath = Join-Path $BaseDir $rawPath
    }

    return $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($rawPath)
}

function Get-InkscapePath {
    param(
        [string]$PreferredPath
    )

    if (-not [string]::IsNullOrWhiteSpace($PreferredPath)) {
        $resolved = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($PreferredPath)
        if (Test-Path -LiteralPath $resolved) {
            return $resolved
        }
        throw "Inkscape executable not found at: $PreferredPath"
    }

    $cmd = Get-Command inkscape -ErrorAction SilentlyContinue
    if ($null -ne $cmd -and -not [string]::IsNullOrWhiteSpace($cmd.Source)) {
        $comCandidate = [System.IO.Path]::ChangeExtension($cmd.Source, ".com")
        if (Test-Path -LiteralPath $comCandidate) {
            return $comCandidate
        }
        return $cmd.Source
    }

    $candidates = @(
        (Join-Path $env:ProgramFiles "Inkscape\\bin\\inkscape.com"),
        (Join-Path $env:ProgramFiles "Inkscape\\bin\\inkscape.exe"),
        (Join-Path $env:ProgramFiles "Inkscape\\inkscape.com"),
        (Join-Path $env:ProgramFiles "Inkscape\\inkscape.exe"),
        (Join-Path ${env:ProgramFiles(x86)} "Inkscape\\bin\\inkscape.com"),
        (Join-Path ${env:ProgramFiles(x86)} "Inkscape\\bin\\inkscape.exe"),
        (Join-Path ${env:ProgramFiles(x86)} "Inkscape\\inkscape.com"),
        (Join-Path ${env:ProgramFiles(x86)} "Inkscape\\inkscape.exe")
    ) | Where-Object { -not [string]::IsNullOrWhiteSpace($_) }

    foreach ($candidate in $candidates) {
        if (Test-Path -LiteralPath $candidate) {
            return $candidate
        }
    }

    throw "Inkscape executable was not found. Set -InkscapePath explicitly."
}

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$svgDirFullPath = Resolve-AbsolutePath -Path $SvgDir -BaseDir $scriptDir
$outDirFullPath = Resolve-AbsolutePath -Path $OutDir -BaseDir $scriptDir
$inkscapeExe = Get-InkscapePath -PreferredPath $InkscapePath

if (-not (Test-Path -LiteralPath $svgDirFullPath)) {
    throw "SVG directory not found: $svgDirFullPath"
}

if (-not (Test-Path -LiteralPath $outDirFullPath)) {
    [void](New-Item -ItemType Directory -Path $outDirFullPath -Force)
}

$svgFiles = @(Get-ChildItem -LiteralPath $svgDirFullPath -Filter *.svg -File)
if ($svgFiles.Count -eq 0) {
    throw "No SVG files found in: $svgDirFullPath"
}

$stagingDir = Join-Path $env:TEMP ("inkscape_export_" + [Guid]::NewGuid().ToString("N"))
try {
    [void](New-Item -ItemType Directory -Path $stagingDir -Force)

    foreach ($svg in $svgFiles) {
        $baseName = [System.IO.Path]::GetFileNameWithoutExtension($svg.Name)
        $stagedSvgPath = Join-Path $stagingDir ($baseName + ".svg")
        $stagedPngPath = Join-Path $stagingDir ($baseName + ".png")
        $outPngPath = Join-Path $outDirFullPath ($baseName + ".png")

        Copy-Item -LiteralPath $svg.FullName -Destination $stagedSvgPath -Force
        if (Test-Path -LiteralPath $stagedPngPath) {
            Remove-Item -LiteralPath $stagedPngPath -Force
        }

        & $inkscapeExe "--batch-process" "--export-type=png" "--export-filename=$stagedPngPath" "--export-area-page" $stagedSvgPath
        if (-not (Test-Path -LiteralPath $stagedPngPath)) {
            throw "Inkscape export failed for: $($svg.FullName)"
        }

        Copy-Item -LiteralPath $stagedPngPath -Destination $outPngPath -Force
        Write-Host "Saved PNG: $outPngPath"
    }
}
finally {
    if (Test-Path -LiteralPath $stagingDir) {
        Remove-Item -LiteralPath $stagingDir -Recurse -Force -ErrorAction SilentlyContinue
    }
}
