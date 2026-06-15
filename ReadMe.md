# image-annotation

独自に定義した注釈情報 JSON をもとに注釈付き画像を生成するツールです。

次のような運用フローを想定しています。

0. 独自定義された JSON スキーマ ([annotation.schema.json](annotation.schema.json)) に基づく、注釈情報 JSON を作る **(生成 AI 利用)**
1. 注釈情報 JSON から注釈付き SVG を生成 **(本ツールで対応)**
2. SVG を Inkscape で PNG に変換 **(本ツールで対応)**

出力は赤枠のみです（説明文パネルは出力しません）。

## 前提

- Windows
- PowerShell 5.1 以上
- Inkscape（CLI 利用可能）
- `annotation.schema.json` と互換の `annotations.json`
- 入力画像は既定で `images/` 配下（`-OriginalImagesDir` で変更可能）

## 実行ファイルの関係

- 本体は `image-annotation.ps1`（PowerShell スクリプト）です。
- `image-annotation_form.bat` は GUI フォームラッパーです。

## PowerShell 実行（引数指定したい場合）

### 一括実行

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\image-annotation.ps1 -SpecPath .\annotations.json -OriginalImagesDir .\images -SvgDir .\annotated_svg -PngDir .\annotated_png
```

このスクリプトは以下を自動実行します。

- 既存 `annotated_svg/*.svg` と `annotated_png/*.png` の削除
- `build_annotated_svg.ps1` で SVG 生成（`-EmbedImage` 付き）
- `build_annotated_png.ps1` で PNG 生成

主な引数:

- `-SpecPath`: 注釈定義 JSON
- `-OriginalImagesDir`: 元画像フォルダ（既定: `.\images`）
- `-SvgDir`: SVG 出力先
- `-PngDir`: PNG 出力先
- `-InkscapePath`: Inkscape 実行ファイルを明示する場合に指定

### GUI で一括実行

`image-annotation_form.bat`（または `image-annotation_form.ps1`）を起動して実行します。

フォームは「ベースディレクトリ + 各ファイル/フォルダ名」を指定する方式です。

- ベースディレクトリ
- 注釈JSON名（既定: `annotations.json`）
- 元画像フォルダ名（既定: `images`）
- SVG 出力先フォルダ名（既定: `annotated_svg`）
- PNG 出力先フォルダ名（既定: `annotated_png`）

### SVG 生成

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\build_annotated_svg.ps1 -SpecPath .\annotations.json -OutDir .\annotated_svg -EmbedImage
```

主な引数:

- `-SpecPath`: 注釈定義 JSON
- `-OutDir`: SVG 出力先
- `-EmbedImage`: 背景画像を SVG に埋め込む

### PNG 生成（SVG -> Inkscape）

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\build_annotated_png.ps1 -SvgDir .\annotated_svg -OutDir .\annotated_png
```

主な引数:

- `-SvgDir`: 入力 SVG フォルダ
- `-OutDir`: 出力 PNG フォルダ
- `-InkscapePath`: Inkscape 実行ファイルを明示する場合に指定

## 命名ルール

出力ファイル名は「元画像ファイル名 + `_annotated`」です。

例:

- 入力: `original_images/001.png`
- SVG: `annotated_svg/001_annotated.svg`
- PNG: `annotated_png/001_annotated.png`

同名衝突時は末尾に連番サフィックス（例: `_2`）が付きます。

## JSON 仕様（ver3）

### 変更点

- 画像サイズはスライドごとに `imageSize` で指定
- 線スタイルは `presentation.stroke` に集約（全スライド共通）
- `instruction` と `label` は将来利用のため保持

### 座標仕様

`highlights` の `x, y, w, h` は正規化座標です。

- `x, y`: 左上座標（0.0 〜 1.0）
- `w, h`: 幅・高さ（0.0 より大きく 1.0 以下）

描画時は次でピクセル変換されます。

- `left = imageWidth * x`
- `top = imageHeight * y`
- `width = imageWidth * w`
- `height = imageHeight * h`

## ファイル説明

- `annotations.json`: 注釈データ本体
- `annotation.schema.json`: `annotations.json` のスキーマ
- `build_annotated_svg.ps1`: JSON から注釈付き SVG を生成
- `build_annotated_png.ps1`: SVG を Inkscape で PNG に変換
- `image-annotation.ps1`: 一括実行（SVG -> PNG）
- `image-annotation_form.ps1`: GUI フォーム（ベースディレクトリ方式）
- `image-annotation_form.bat`: GUI フォームのダブルクリック実行
- `images/` または任意フォルダ: 入力画像フォルダ
- `annotated_svg/`: 生成された SVG
- `annotated_png/`: 生成された PNG
- `output.md`: 元手順テキスト（文脈参照用）

## テストデータ

- `test-data1`: 単体の説明文・画像のみ
- `test-data2`: 複数の説明文・画像

## ライセンス

このプロジェクトは MIT ライセンスです。詳細は [LICENSE](LICENSE) を参照してください.
