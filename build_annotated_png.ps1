# build_annotated_png.ps1
# 概要: 注釈付き SVG ファイル群を Inkscape でバッチ変換し、PNG 画像を出力するスクリプト

param(
    [Parameter(Mandatory = $false)]
    [string]$SvgDir = ".\\annotated_svg",   # 入力 SVG ファイルが格納されたディレクトリ（既定: .\annotated_svg）

    [Parameter(Mandatory = $false)]
    [string]$OutDir = ".\\annotated_png",    # 出力 PNG ファイルを保存するディレクトリ（既定: .\annotated_png）

    [Parameter(Mandatory = $false)]
    [string]$InkscapePath                    # Inkscape 実行ファイルのパス（省略時は PATH または既定のインストール先を検索）
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

# Resolve-AbsolutePath
# 指定されたパスを絶対パスに変換する。相対パスの場合は $BaseDir を起点として結合する。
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

# Get-InkscapePath
# Inkscape の実行可能ファイル（inkscape.com / inkscape.exe）のパスを解決する。
# 優先的に $PreferredPath を試し、次に PATH 上の inkscape、最後に Program Files 内の既知の場所を検索する。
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

    # PATH から inkscape コマンドを検索
    $cmd = Get-Command inkscape -ErrorAction SilentlyContinue
    if ($null -ne $cmd -and -not [string]::IsNullOrWhiteSpace($cmd.Source)) {
        # inkscape.exe が見つかった場合、同じ場所にある inkscape.com を優先（コンソール出力を抑制するため）
        $comCandidate = [System.IO.Path]::ChangeExtension($cmd.Source, ".com")
        if (Test-Path -LiteralPath $comCandidate) {
            return $comCandidate
        }
        return $cmd.Source
    }

    # Program Files 以下の一般的なインストール先を候補として列挙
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

# === メイン処理開始 ===

# スクリプト自身が配置されているディレクトリを取得
$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$svgDirFullPath = Resolve-AbsolutePath -Path $SvgDir -BaseDir $scriptDir
$outDirFullPath = Resolve-AbsolutePath -Path $OutDir -BaseDir $scriptDir
$inkscapeExe = Get-InkscapePath -PreferredPath $InkscapePath

# 入力 SVG ディレクトリの存在確認
if (-not (Test-Path -LiteralPath $svgDirFullPath)) {
    throw "SVG directory not found: $svgDirFullPath"
}

# 出力ディレクトリが存在しなければ作成
if (-not (Test-Path -LiteralPath $outDirFullPath)) {
    [void](New-Item -ItemType Directory -Path $outDirFullPath -Force)
}

# SVG ファイル一覧を取得
$svgFiles = @(Get-ChildItem -LiteralPath $svgDirFullPath -Filter *.svg -File)
if ($svgFiles.Count -eq 0) {
    throw "No SVG files found in: $svgDirFullPath"
}

# 一時ディレクトリを作成し、Inkscape で SVG → PNG 変換を実行
# 日本語ファイル名などで問題が起きないよう、一時ディレクトリにコピーしてから変換する
$stagingDir = Join-Path $env:TEMP ("inkscape_export_" + [Guid]::NewGuid().ToString("N"))
try {
    [void](New-Item -ItemType Directory -Path $stagingDir -Force)

    foreach ($svg in $svgFiles) {
        $baseName = [System.IO.Path]::GetFileNameWithoutExtension($svg.Name)
        $stagedSvgPath = Join-Path $stagingDir ($baseName + ".svg")
        $stagedPngPath = Join-Path $stagingDir ($baseName + ".png")
        $outPngPath = Join-Path $outDirFullPath ($baseName + ".png")

        # SVG ファイルを一時ディレクトリにコピー
        Copy-Item -LiteralPath $svg.FullName -Destination $stagedSvgPath -Force
        # 以前の変換結果があれば削除
        if (Test-Path -LiteralPath $stagedPngPath) {
            Remove-Item -LiteralPath $stagedPngPath -Force
        }

        # Inkscape をバッチモードで起動し、SVG を PNG に変換（ページ全体をエクスポート）
        & $inkscapeExe "--batch-process" "--export-type=png" "--export-filename=$stagedPngPath" "--export-area-page" $stagedSvgPath
        if (-not (Test-Path -LiteralPath $stagedPngPath)) {
            throw "Inkscape export failed for: $($svg.FullName)"
        }

        # 変換された PNG を出力ディレクトリへコピー
        Copy-Item -LiteralPath $stagedPngPath -Destination $outPngPath -Force
        Write-Host "Saved PNG: $outPngPath"
    }
}
finally {
    # 一時ディレクトリをクリーンアップ
    if (Test-Path -LiteralPath $stagingDir) {
        Remove-Item -LiteralPath $stagingDir -Recurse -Force -ErrorAction SilentlyContinue
    }
}
