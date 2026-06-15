param(
    [Parameter(Mandatory = $false)]
    [string]$SpecPath = ".\\annotations.json",

    [Parameter(Mandatory = $false)]
    [string]$OriginalImagesDir = ".\\images",

    [Parameter(Mandatory = $false)]
    [string]$SvgDir = ".\\annotated_svg",

    [Parameter(Mandatory = $false)]
    [string]$PngDir = ".\\annotated_png",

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

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$svgScript = Join-Path $scriptDir "build_annotated_svg.ps1"
$pngScript = Join-Path $scriptDir "build_annotated_png.ps1"

$specFullPath = Resolve-AbsolutePath -Path $SpecPath -BaseDir $scriptDir
$imagesFullPath = Resolve-AbsolutePath -Path $OriginalImagesDir -BaseDir $scriptDir

if (-not (Test-Path -LiteralPath $specFullPath)) {
    throw "Spec file not found: $specFullPath"
}
if (-not (Test-Path -LiteralPath $imagesFullPath)) {
    throw "Original images directory not found: $imagesFullPath"
}

if (-not (Test-Path -LiteralPath $svgScript)) {
    throw "Script not found: $svgScript"
}
if (-not (Test-Path -LiteralPath $pngScript)) {
    throw "Script not found: $pngScript"
}

$svgOutDir = Resolve-AbsolutePath -Path $SvgDir -BaseDir $scriptDir
$pngOutDir = Resolve-AbsolutePath -Path $PngDir -BaseDir $scriptDir

if (Test-Path -LiteralPath $svgOutDir) {
    Get-ChildItem -LiteralPath $svgOutDir -Filter *.svg -File | Remove-Item -Force
}
if (Test-Path -LiteralPath $pngOutDir) {
    Get-ChildItem -LiteralPath $pngOutDir -Filter *.png -File | Remove-Item -Force
}

$runtimeSpecPath = Join-Path $env:TEMP ("annotations_runtime_" + [guid]::NewGuid().ToString("N") + ".json")

try {
    $specText = Get-Content -LiteralPath $specFullPath -Raw -Encoding UTF8
    $specObj = $specText | ConvertFrom-Json

    foreach ($slide in $specObj.presentation.slides) {
        $leafName = [System.IO.Path]::GetFileName([string]$slide.image)
        if ([string]::IsNullOrWhiteSpace($leafName)) {
            throw "slide.image has invalid value in spec."
        }

        $slide.image = Join-Path $imagesFullPath $leafName
    }

    $runtimeSpecText = $specObj | ConvertTo-Json -Depth 20
    [System.IO.File]::WriteAllText($runtimeSpecPath, $runtimeSpecText, [System.Text.UTF8Encoding]::new($false))

    & $svgScript -SpecPath $runtimeSpecPath -OutDir $svgOutDir -EmbedImage

    if ([string]::IsNullOrWhiteSpace($InkscapePath)) {
        & $pngScript -SvgDir $svgOutDir -OutDir $pngOutDir
    }
    else {
        & $pngScript -SvgDir $svgOutDir -OutDir $pngOutDir -InkscapePath $InkscapePath
    }
}
finally {
    if (Test-Path -LiteralPath $runtimeSpecPath) {
        Remove-Item -LiteralPath $runtimeSpecPath -Force -ErrorAction SilentlyContinue
    }
}

Write-Host "image-annotation pipeline completed."
