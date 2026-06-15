param(
    [Parameter(Mandatory = $false)]
    [string]$SpecPath = ".\\annotations.json",

    [Parameter(Mandatory = $false)]
    [string]$OutDir = ".\\annotated_svg",

    [Parameter(Mandatory = $false)]
    [switch]$EmbedImage
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

Add-Type -AssemblyName System.Drawing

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

function ConvertTo-XmlEscapedText {
    param(
        [Parameter(Mandatory = $true)]
        [AllowEmptyString()]
        [string]$Text
    )

    return [System.Security.SecurityElement]::Escape($Text)
}

function Get-RelativePathCompat {
    param(
        [Parameter(Mandatory = $true)]
        [string]$BasePath,
        [Parameter(Mandatory = $true)]
        [string]$TargetPath
    )

    $baseFull = [System.IO.Path]::GetFullPath($BasePath)
    $targetFull = [System.IO.Path]::GetFullPath($TargetPath)

    if (-not $baseFull.EndsWith([System.IO.Path]::DirectorySeparatorChar)) {
        $baseFull += [System.IO.Path]::DirectorySeparatorChar
    }

    $baseUri = New-Object System.Uri($baseFull)
    $targetUri = New-Object System.Uri($targetFull)
    $relativeUri = $baseUri.MakeRelativeUri($targetUri)
    $relative = [System.Uri]::UnescapeDataString($relativeUri.ToString())
    return $relative.Replace('/', [System.IO.Path]::DirectorySeparatorChar)
}

function Assert-JsonShape {
    param(
        [Parameter(Mandatory = $true)]
        $Spec
    )

    if ($null -eq $Spec.version -or $Spec.version -ne "1.0") {
        throw "spec.version must be '1.0'."
    }

    if ($null -eq $Spec.presentation -or $null -eq $Spec.presentation.slides -or $Spec.presentation.slides.Count -lt 1) {
        throw "presentation.slides must contain at least one slide."
    }

    if ($null -ne $Spec.presentation.stroke) {
        if ($null -ne $Spec.presentation.stroke.rgb -and [string]$Spec.presentation.stroke.rgb -notmatch '^[0-9A-Fa-f]{6}$') {
            throw "presentation.stroke.rgb must be 6-digit hex color."
        }

        if ($null -ne $Spec.presentation.stroke.widthPt -and [double]$Spec.presentation.stroke.widthPt -le 0) {
            throw "presentation.stroke.widthPt must be greater than 0."
        }
    }

    foreach ($slide in $Spec.presentation.slides) {
        if ([string]::IsNullOrWhiteSpace([string]$slide.image)) {
            throw "slide.image is required."
        }

        if ($null -eq $slide.imageSize) {
            throw "slide.imageSize is required."
        }

        if ($slide.imageSize.widthPx -le 0 -or $slide.imageSize.heightPx -le 0) {
            throw "slide.imageSize.widthPx and slide.imageSize.heightPx must be positive values."
        }

        if ([string]::IsNullOrWhiteSpace([string]$slide.instruction)) {
            throw "slide.instruction is required."
        }

        if ($null -eq $slide.highlights -or $slide.highlights.Count -lt 1) {
            throw "slide.highlights must contain at least one item."
        }

        foreach ($hl in $slide.highlights) {
            foreach ($k in @("x", "y", "w", "h")) {
                if ($null -eq $hl.$k) {
                    throw "highlight.$k is required."
                }
            }

            if ($hl.x -lt 0 -or $hl.x -gt 1 -or $hl.y -lt 0 -or $hl.y -gt 1) {
                throw "highlight x,y must be in range [0,1]."
            }

            if ($hl.w -le 0 -or $hl.w -gt 1 -or $hl.h -le 0 -or $hl.h -gt 1) {
                throw "highlight w,h must be in range (0,1]."
            }

            if (($hl.x + $hl.w) -gt 1 -or ($hl.y + $hl.h) -gt 1) {
                throw "highlight rectangle must be within image bounds."
            }
        }
    }
}

$specFullPath = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($SpecPath)
$specDir = Split-Path -Parent $specFullPath
$outDirFullPath = Resolve-AbsolutePath -Path $OutDir -BaseDir $specDir

if (-not (Test-Path -LiteralPath $outDirFullPath)) {
    [void](New-Item -ItemType Directory -Path $outDirFullPath -Force)
}

$specText = Get-Content -LiteralPath $specFullPath -Raw -Encoding UTF8
$spec = $specText | ConvertFrom-Json
Assert-JsonShape -Spec $spec

$slideIndex = 1
$outputNameCounts = @{}
foreach ($slideSpec in $spec.presentation.slides) {
    $imagePath = Resolve-AbsolutePath -Path ([string]$slideSpec.image) -BaseDir $specDir
    if (-not (Test-Path -LiteralPath $imagePath)) {
        throw "Image not found: $imagePath"
    }

    $image = [System.Drawing.Image]::FromFile($imagePath)
    try {
        $actualWidth = [double]$image.Width
        $actualHeight = [double]$image.Height
    }
    finally {
        $image.Dispose()
    }

    $imgWidth = [double]$slideSpec.imageSize.widthPx
    $imgHeight = [double]$slideSpec.imageSize.heightPx

    if ($actualWidth -ne $imgWidth -or $actualHeight -ne $imgHeight) {
        Write-Warning "imageSize differs from actual image dimensions: $imagePath (actual ${actualWidth}x${actualHeight}, declared ${imgWidth}x${imgHeight})"
    }

    $imageHref = $null
    if ($EmbedImage.IsPresent) {
        $bytes = [System.IO.File]::ReadAllBytes($imagePath)
        $base64 = [System.Convert]::ToBase64String($bytes)
        $ext = [System.IO.Path]::GetExtension($imagePath).ToLowerInvariant()
        $mime = if ($ext -eq ".jpg" -or $ext -eq ".jpeg") { "image/jpeg" } elseif ($ext -eq ".webp") { "image/webp" } else { "image/png" }
        $imageHref = "data:" + $mime + ";base64," + $base64
    }
    else {
        $relativeImagePath = (Get-RelativePathCompat -BasePath $outDirFullPath -TargetPath $imagePath).Replace("\\", "/")
        $imageHref = ConvertTo-XmlEscapedText -Text $relativeImagePath
    }

    $baseName = [string]$slideSpec.id
    if ([string]::IsNullOrWhiteSpace($baseName)) {
        $baseName = [System.IO.Path]::GetFileNameWithoutExtension($imagePath)
    }
    if ([string]::IsNullOrWhiteSpace($baseName)) {
        $baseName = "slide-" + ('{0:D3}' -f $slideIndex)
    }

    $invalidChars = [IO.Path]::GetInvalidFileNameChars()
    $invalidPattern = '[' + [regex]::Escape((-join $invalidChars)) + ']'
    $safeBaseName = [regex]::Replace($baseName, $invalidPattern, '_').TrimEnd('.', ' ')
    if ([string]::IsNullOrWhiteSpace($safeBaseName)) {
        $safeBaseName = "slide-" + ('{0:D3}' -f $slideIndex)
    }

    $outputBase = $safeBaseName
    if ($outputNameCounts.ContainsKey($outputBase)) {
        $outputNameCounts[$outputBase] = [int]$outputNameCounts[$outputBase] + 1
        $outputBase = $outputBase + "_" + $outputNameCounts[$outputBase]
    }
    else {
        $outputNameCounts[$outputBase] = 1
    }

    $svgPath = Join-Path $outDirFullPath ($outputBase + ".svg")

    $builder = New-Object System.Text.StringBuilder
    [void]$builder.AppendLine('<?xml version="1.0" encoding="UTF-8"?>')
    [void]$builder.AppendLine('<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" width="' + $imgWidth + '" height="' + $imgHeight + '" viewBox="0 0 ' + $imgWidth + ' ' + $imgHeight + '">')
    [void]$builder.AppendLine('  <image x="0" y="0" width="' + $imgWidth + '" height="' + $imgHeight + '" href="' + $imageHref + '" xlink:href="' + $imageHref + '" />')

    foreach ($hl in $slideSpec.highlights) {
        $x = [double]$hl.x
        $y = [double]$hl.y
        $w = [double]$hl.w
        $h = [double]$hl.h

        $left = [Math]::Round($imgWidth * $x, 2)
        $top = [Math]::Round($imgHeight * $y, 2)
        $width = [Math]::Round($imgWidth * $w, 2)
        $height = [Math]::Round($imgHeight * $h, 2)

        $strokeHex = "FF0000"
        if ($null -ne $spec.presentation.stroke -and -not [string]::IsNullOrWhiteSpace([string]$spec.presentation.stroke.rgb)) {
            $strokeHex = [string]$spec.presentation.stroke.rgb
        }

        $strokeWidth = 3.0
        if ($null -ne $spec.presentation.stroke -and $null -ne $spec.presentation.stroke.widthPt) {
            # Convert approximately from point to px at 96dpi.
            $strokeWidth = [Math]::Round(([double]$spec.presentation.stroke.widthPt * 96.0 / 72.0), 2)
        }

        [void]$builder.AppendLine('  <rect x="' + $left + '" y="' + $top + '" width="' + $width + '" height="' + $height + '" fill="none" stroke="#' + $strokeHex + '" stroke-width="' + $strokeWidth + '" />')
    }

    [void]$builder.AppendLine('</svg>')

    [System.IO.File]::WriteAllText($svgPath, $builder.ToString(), [System.Text.UTF8Encoding]::new($false))
    Write-Host "Saved SVG: $svgPath"

    $slideIndex++
}
