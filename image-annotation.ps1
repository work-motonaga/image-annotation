# ============================================================================
# image-annotation.ps1
# 注釈情報JSONから注釈付きSVGを生成し、InkscapeでPNGに変換する一括パイプライン
# ============================================================================

param(
    [Parameter(Mandatory = $false)]
    [string]$SpecPath = ".\\annotations.json",          # 注釈定義JSONのパス

    [Parameter(Mandatory = $false)]
    [string]$OriginalImagesDir = ".\\images",           # 元画像フォルダのパス

    [Parameter(Mandatory = $false)]
    [string]$SvgDir = ".\\annotated_svg",               # SVG出力先フォルダ

    [Parameter(Mandatory = $false)]
    [string]$PngDir = ".\\annotated_png",               # PNG出力先フォルダ

    [Parameter(Mandatory = $false)]
    [string]$InkscapePath                               # Inkscape実行ファイルのパス（省略時は自動検出）
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

# ----------------------------------------------------------------------------
# 関数: Resolve-AbsolutePath
# 相対パスを絶対パスに解決する
#   -Path:     解決するパス文字列
#   -BaseDir:  基準となるディレクトリ（相対パスの起点）
# ----------------------------------------------------------------------------
function Resolve-AbsolutePath {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Path,
        [Parameter(Mandatory = $true)]
        [string]$BaseDir
    )

    $rawPath = $Path
    if (-not [System.IO.Path]::IsPathRooted($rawPath)) {
        # ルート指定がない場合は基準ディレクトリと結合する
        $rawPath = Join-Path $BaseDir $rawPath
    }

    return $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($rawPath)
}

# スクリプト自身が置かれているディレクトリを取得
$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path

# 呼び出すサブスクリプトのパスを組み立て
$svgScript = Join-Path $scriptDir "build_annotated_svg.ps1"
$pngScript = Join-Path $scriptDir "build_annotated_png.ps1"

# 引数のパスを絶対パスに変換（相対パスはスクリプト位置基準）
$specFullPath = Resolve-AbsolutePath -Path $SpecPath -BaseDir $scriptDir
$imagesFullPath = Resolve-AbsolutePath -Path $OriginalImagesDir -BaseDir $scriptDir

# ----- 入力ファイル／ディレクトリの存在チェック -----
if (-not (Test-Path -LiteralPath $specFullPath)) {
    throw "Spec file not found: $specFullPath"
}
if (-not (Test-Path -LiteralPath $imagesFullPath)) {
    throw "Original images directory not found: $imagesFullPath"
}

# ----- サブスクリプトの存在チェック -----
if (-not (Test-Path -LiteralPath $svgScript)) {
    throw "Script not found: $svgScript"
}
if (-not (Test-Path -LiteralPath $pngScript)) {
    throw "Script not found: $pngScript"
}

# 出力先ディレクトリの絶対パスを取得
$svgOutDir = Resolve-AbsolutePath -Path $SvgDir -BaseDir $scriptDir
$pngOutDir = Resolve-AbsolutePath -Path $PngDir -BaseDir $scriptDir

# ----- 既存の出力ファイルを削除（クリーン状態で再生成） -----
if (Test-Path -LiteralPath $svgOutDir) {
    Get-ChildItem -LiteralPath $svgOutDir -Filter *.svg -File | Remove-Item -Force
}
if (Test-Path -LiteralPath $pngOutDir) {
    Get-ChildItem -LiteralPath $pngOutDir -Filter *.png -File | Remove-Item -Force
}

# ランタイム用の一時JSONファイルパス（元画像のパスを絶対パスに書き換えたものを格納）
$runtimeSpecPath = Join-Path $env:TEMP ("annotations_runtime_" + [guid]::NewGuid().ToString("N") + ".json")

try {
    # ----- 注釈JSON 読み込み -----
    $specText = Get-Content -LiteralPath $specFullPath -Raw -Encoding UTF8
    $specObj = $specText | ConvertFrom-Json

    # 各スライドの image プロパティを、元画像フォルダを基準にした絶対パスに書き換える
    foreach ($slide in $specObj.presentation.slides) {
        $leafName = [System.IO.Path]::GetFileName([string]$slide.image)
        if ([string]::IsNullOrWhiteSpace($leafName)) {
            throw "slide.image has invalid value in spec."
        }

        $slide.image = Join-Path $imagesFullPath $leafName
    }

    # 書き換えたJSONを一時ファイルに保存
    $runtimeSpecText = $specObj | ConvertTo-Json -Depth 20
    [System.IO.File]::WriteAllText($runtimeSpecPath, $runtimeSpecText, [System.Text.UTF8Encoding]::new($false))

    # ----- SVG 生成（背景画像埋め込み） -----
    & $svgScript -SpecPath $runtimeSpecPath -OutDir $svgOutDir -EmbedImage

    # ----- PNG 変換（Inkscape CLI） -----
    if ([string]::IsNullOrWhiteSpace($InkscapePath)) {
        & $pngScript -SvgDir $svgOutDir -OutDir $pngOutDir
    }
    else {
        & $pngScript -SvgDir $svgOutDir -OutDir $pngOutDir -InkscapePath $InkscapePath
    }
}
finally {
    # ----- 後処理：一時JSONファイルを削除 -----
    if (Test-Path -LiteralPath $runtimeSpecPath) {
        Remove-Item -LiteralPath $runtimeSpecPath -Force -ErrorAction SilentlyContinue
    }
}

Write-Host "image-annotation pipeline completed."
