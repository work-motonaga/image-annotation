Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

if ([Threading.Thread]::CurrentThread.ApartmentState -ne [Threading.ApartmentState]::STA) {
    [Windows.Forms.MessageBox]::Show(
        "このスクリプトは STA モードで実行する必要があります。`n例: powershell.exe -STA -File .\\image-annotation_form.ps1",
        "image-annotation フォーム",
        [Windows.Forms.MessageBoxButtons]::OK,
        [Windows.Forms.MessageBoxIcon]::Error
    ) | Out-Null
    exit 1
}

$scriptRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
$pipelinePath = Join-Path $scriptRoot "image-annotation.ps1"
if (-not (Test-Path -LiteralPath $pipelinePath)) {
    [Windows.Forms.MessageBox]::Show(
        "同じフォルダー内に image-annotation.ps1 が見つかりません。",
        "image-annotation フォーム",
        [Windows.Forms.MessageBoxButtons]::OK,
        [Windows.Forms.MessageBoxIcon]::Error
    ) | Out-Null
    exit 1
}

function New-Label([string]$text) {
    $label = New-Object Windows.Forms.Label
    $label.AutoSize = $true
    $label.Text = $text
    return $label
}

$form = New-Object Windows.Forms.Form
$form.Text = "image-annotation フォーム"
$form.StartPosition = "CenterScreen"
$form.AutoScaleMode = [Windows.Forms.AutoScaleMode]::Dpi
$baseFont = [Windows.Forms.SystemInformation]::MenuFont
$scaledSize = [single]($baseFont.Size * 1.15)
$fontStyle = [Drawing.FontStyle]$baseFont.Style
$form.Font = [Drawing.Font]::new($baseFont.FontFamily, $scaledSize, $fontStyle)
$form.AutoSize = $true
$form.AutoSizeMode = [Windows.Forms.AutoSizeMode]::GrowAndShrink
$form.FormBorderStyle = [Windows.Forms.FormBorderStyle]::FixedDialog
$form.MaximizeBox = $false
$form.MinimizeBox = $false
$form.Padding = New-Object Windows.Forms.Padding(12)

$root = New-Object Windows.Forms.TableLayoutPanel
$root.Dock = [Windows.Forms.DockStyle]::Fill
$root.AutoSize = $true
$root.AutoSizeMode = [Windows.Forms.AutoSizeMode]::GrowAndShrink
$root.ColumnCount = 1
$root.RowCount = 5
$root.Margin = New-Object Windows.Forms.Padding(0)
$root.Padding = New-Object Windows.Forms.Padding(0)
$form.Controls.Add($root)

$lblIntro = New-Object Windows.Forms.Label
$lblIntro.AutoSize = $true
$lblIntro.MaximumSize = New-Object Drawing.Size(760, 0)
$lblIntro.Text = @"
1) ベースディレクトリを指定します。
2) 注釈JSON/元画像/SVG出力先/PNG出力先の名前を指定します。
3) [開始] を押すと SVG -> PNG 変換を実行します。
"@
$lblIntro.Margin = New-Object Windows.Forms.Padding(0, 0, 0, 10)
$root.Controls.Add($lblIntro)

$groupPaths = New-Object Windows.Forms.GroupBox
$groupPaths.Text = "フォルダ設定"
$groupPaths.AutoSize = $true
$groupPaths.AutoSizeMode = [Windows.Forms.AutoSizeMode]::GrowAndShrink
$groupPaths.Dock = [Windows.Forms.DockStyle]::Top
$groupPaths.Padding = New-Object Windows.Forms.Padding(10)
$groupPaths.Margin = New-Object Windows.Forms.Padding(0, 0, 0, 10)
$root.Controls.Add($groupPaths)

$pathLayout = New-Object Windows.Forms.TableLayoutPanel
$pathLayout.AutoSize = $true
$pathLayout.AutoSizeMode = [Windows.Forms.AutoSizeMode]::GrowAndShrink
$pathLayout.ColumnCount = 3
$pathLayout.RowCount = 6
$pathLayout.Dock = [Windows.Forms.DockStyle]::Fill
$pathLayout.ColumnStyles.Add((New-Object Windows.Forms.ColumnStyle([Windows.Forms.SizeType]::AutoSize)))
$pathLayout.ColumnStyles.Add((New-Object Windows.Forms.ColumnStyle([Windows.Forms.SizeType]::Percent, 100)))
$pathLayout.ColumnStyles.Add((New-Object Windows.Forms.ColumnStyle([Windows.Forms.SizeType]::AutoSize)))
$groupPaths.Controls.Add($pathLayout)

$lblBase = New-Label "ベースディレクトリ"
$pathLayout.Controls.Add($lblBase, 0, 0)

$txtBase = New-Object Windows.Forms.TextBox
$txtBase.Width = 620
$txtBase.Text = $scriptRoot
$txtBase.Anchor = [Windows.Forms.AnchorStyles]::Left -bor [Windows.Forms.AnchorStyles]::Right
$pathLayout.Controls.Add($txtBase, 1, 0)

$btnBase = New-Object Windows.Forms.Button
$btnBase.Text = "参照..."
$btnBase.AutoSize = $true
$pathLayout.Controls.Add($btnBase, 2, 0)

$lblSpec = New-Label "注釈JSON名"
$pathLayout.Controls.Add($lblSpec, 0, 1)

$txtSpec = New-Object Windows.Forms.TextBox
$txtSpec.Width = 620
$txtSpec.Text = "annotations.json"
$txtSpec.Anchor = [Windows.Forms.AnchorStyles]::Left -bor [Windows.Forms.AnchorStyles]::Right
$pathLayout.Controls.Add($txtSpec, 1, 1)
$pathLayout.Controls.Add((New-Object Windows.Forms.Label), 2, 1)

$lblOriginal = New-Label "元画像フォルダ名"
$pathLayout.Controls.Add($lblOriginal, 0, 2)

$txtOriginal = New-Object Windows.Forms.TextBox
$txtOriginal.Width = 620
$txtOriginal.Text = "images"
$txtOriginal.Anchor = [Windows.Forms.AnchorStyles]::Left -bor [Windows.Forms.AnchorStyles]::Right
$pathLayout.Controls.Add($txtOriginal, 1, 2)
$pathLayout.Controls.Add((New-Object Windows.Forms.Label), 2, 2)

$lblSvg = New-Label "SVG 出力先フォルダ名"
$pathLayout.Controls.Add($lblSvg, 0, 3)

$txtSvg = New-Object Windows.Forms.TextBox
$txtSvg.Width = 620
$txtSvg.Text = "annotated_svg"
$txtSvg.Anchor = [Windows.Forms.AnchorStyles]::Left -bor [Windows.Forms.AnchorStyles]::Right
$pathLayout.Controls.Add($txtSvg, 1, 3)
$pathLayout.Controls.Add((New-Object Windows.Forms.Label), 2, 3)

$lblPng = New-Label "PNG 出力先フォルダ名"
$pathLayout.Controls.Add($lblPng, 0, 4)

$txtPng = New-Object Windows.Forms.TextBox
$txtPng.Width = 620
$txtPng.Text = "annotated_png"
$txtPng.Anchor = [Windows.Forms.AnchorStyles]::Left -bor [Windows.Forms.AnchorStyles]::Right
$pathLayout.Controls.Add($txtPng, 1, 4)
$pathLayout.Controls.Add((New-Object Windows.Forms.Label), 2, 4)

$lblPreview = New-Object Windows.Forms.Label
$lblPreview.AutoSize = $true
$lblPreview.MaximumSize = New-Object Drawing.Size(700, 0)
$lblPreview.Margin = New-Object Windows.Forms.Padding(0, 6, 0, 0)
$pathLayout.Controls.Add($lblPreview, 1, 5)
$pathLayout.SetColumnSpan($lblPreview, 2)

$panelActions = New-Object Windows.Forms.FlowLayoutPanel
$panelActions.AutoSize = $true
$panelActions.AutoSizeMode = [Windows.Forms.AutoSizeMode]::GrowAndShrink
$panelActions.FlowDirection = [Windows.Forms.FlowDirection]::LeftToRight
$panelActions.Dock = [Windows.Forms.DockStyle]::Top
$panelActions.Margin = New-Object Windows.Forms.Padding(0, 0, 0, 8)
$root.Controls.Add($panelActions)

$btnStart = New-Object Windows.Forms.Button
$btnStart.Text = "開始"
$btnStart.AutoSize = $true
$btnStart.Padding = New-Object Windows.Forms.Padding(10, 4, 10, 4)
$panelActions.Controls.Add($btnStart)

$lblStatus = New-Object Windows.Forms.Label
$lblStatus.AutoSize = $true
$lblStatus.MaximumSize = New-Object Drawing.Size(760, 0)
$lblStatus.Text = "準備完了"
$root.Controls.Add($lblStatus)

$folderDialog = New-Object Windows.Forms.FolderBrowserDialog
$folderDialog.Description = "フォルダを選択してください"
$folderDialog.ShowNewFolderButton = $true

function Resolve-FromBase {
    param(
        [Parameter(Mandatory = $true)]
        [string]$BaseDir,
        [Parameter(Mandatory = $true)]
        [string]$Value
    )

    if ([System.IO.Path]::IsPathRooted($Value)) {
        return $Value
    }

    return Join-Path $BaseDir $Value
}

function Update-Preview {
    $base = $txtBase.Text.Trim()
    $specName = $txtSpec.Text.Trim()
    $origName = $txtOriginal.Text.Trim()
    $svgName = $txtSvg.Text.Trim()
    $pngName = $txtPng.Text.Trim()

    if ([string]::IsNullOrWhiteSpace($base) -or
        [string]::IsNullOrWhiteSpace($specName) -or
        [string]::IsNullOrWhiteSpace($origName) -or
        [string]::IsNullOrWhiteSpace($svgName) -or
        [string]::IsNullOrWhiteSpace($pngName)) {
        $lblPreview.Text = "実行パスプレビュー: （未設定）"
        return
    }

    $specPath = Resolve-FromBase -BaseDir $base -Value $specName
    $origPath = Resolve-FromBase -BaseDir $base -Value $origName
    $svgPath = Resolve-FromBase -BaseDir $base -Value $svgName
    $pngPath = Resolve-FromBase -BaseDir $base -Value $pngName

    $lblPreview.Text = "実行パスプレビュー:`nJSON: $specPath`n元画像: $origPath`nSVG: $svgPath`nPNG: $pngPath"
}

$btnBase.Add_Click({
    if (Test-Path -LiteralPath $txtBase.Text) {
        $folderDialog.SelectedPath = $txtBase.Text
    }
    if ($folderDialog.ShowDialog() -eq [Windows.Forms.DialogResult]::OK) {
        $txtBase.Text = $folderDialog.SelectedPath
        Update-Preview
    }
})

$txtBase.Add_TextChanged({ Update-Preview })
$txtSpec.Add_TextChanged({ Update-Preview })
$txtOriginal.Add_TextChanged({ Update-Preview })
$txtSvg.Add_TextChanged({ Update-Preview })
$txtPng.Add_TextChanged({ Update-Preview })

$btnStart.Add_Click({
    try {
        $btnStart.Enabled = $false
        $form.UseWaitCursor = $true
        [Windows.Forms.Application]::DoEvents()

        $baseDir = $txtBase.Text.Trim()
        $specName = $txtSpec.Text.Trim()
        $originalName = $txtOriginal.Text.Trim()
        $svgName = $txtSvg.Text.Trim()
        $pngName = $txtPng.Text.Trim()

        if ([string]::IsNullOrWhiteSpace($baseDir)) {
            throw "ベースディレクトリを指定してください。"
        }
        if ([string]::IsNullOrWhiteSpace($specName)) {
            throw "注釈JSON名を指定してください。"
        }
        if ([string]::IsNullOrWhiteSpace($originalName)) {
            throw "元画像フォルダ名を指定してください。"
        }
        if ([string]::IsNullOrWhiteSpace($svgName)) {
            throw "SVG 出力先フォルダ名を指定してください。"
        }
        if ([string]::IsNullOrWhiteSpace($pngName)) {
            throw "PNG 出力先フォルダ名を指定してください。"
        }

        if (-not (Test-Path -LiteralPath $baseDir)) {
            throw "ベースディレクトリが見つかりません: $baseDir"
        }

        $specPath = Resolve-FromBase -BaseDir $baseDir -Value $specName
        $originalDir = Resolve-FromBase -BaseDir $baseDir -Value $originalName
        $svgDir = Resolve-FromBase -BaseDir $baseDir -Value $svgName
        $pngDir = Resolve-FromBase -BaseDir $baseDir -Value $pngName

        if (-not (Test-Path -LiteralPath $specPath)) {
            throw "注釈JSONが見つかりません: $specPath"
        }
        if (-not (Test-Path -LiteralPath $originalDir)) {
            throw "元画像フォルダが見つかりません: $originalDir"
        }

        & $pipelinePath -SpecPath $specPath -OriginalImagesDir $originalDir -SvgDir $svgDir -PngDir $pngDir

        $lblStatus.Text = "完了: PNG=$pngDir"
        [Windows.Forms.MessageBox]::Show(
            "変換が完了しました。`n`n元画像:`n$originalDir`n`nSVG:`n$svgDir`n`nPNG:`n$pngDir",
            "image-annotation フォーム",
            [Windows.Forms.MessageBoxButtons]::OK,
            [Windows.Forms.MessageBoxIcon]::Information
        ) | Out-Null
    }
    catch {
        $lblStatus.Text = "失敗: " + $_.Exception.Message
        [Windows.Forms.MessageBox]::Show(
            $_.Exception.Message,
            "image-annotation フォーム",
            [Windows.Forms.MessageBoxButtons]::OK,
            [Windows.Forms.MessageBoxIcon]::Error
        ) | Out-Null
    }
    finally {
        $form.UseWaitCursor = $false
        $btnStart.Enabled = $true
    }
})

Update-Preview
[void]$form.ShowDialog()
