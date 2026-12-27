# 次の1体を図鑑に追加する

[図鑑に戻る](./)　・　[登録データ](catalog.json)　・　[制作元](Source/)　・　[初版の確認記録](Source/Verification.md)

**普段の依頼は「このキャラもハコ舟の図鑑に追加して」で足ります。** 新しい原画や動画が別の場所にある場合は、その場所も伝えてください。以降は制作担当向けの手順です。

## 保存場所と版の残し方

- GitHub の `desert_rats` にある `hakobune-pc` ブランチの `PC/Characters` を使う。入口のURLを固定し、同じキャラクターの改良は既存のページから旧版にも戻れるようにする。
- 既存のゲーム素材と制作元は参照先を登録する。新しい資料は主に `Media/`、`Source/` へ置く。元の配布ZIP、作業キャッシュ、実セーブ、外部作品の参考資料、非公開のやり取りを一括で追加しない。公開対象に含めてよいものを選ぶ。
- 既存の呼び方は検索用の別名にも残す。図鑑番号が重なっても、名前と固有のIDで区別する。未採用の試作は `archive` に置く。
- 本編への組み込みは独立した判断。この図鑑を追加してもゲーム内の登場状況は変わらない。

## 登録するもの

1. [catalog.json](catalog.json) の `items` 内で近い1体を複製する。基本の立体なら `pico`、セル塗りの生物なら `aogami`、旧版もある場合は `kemuri` が例になる。顔や体格を見分けられる1方向を選び、先頭の見本に使う。
2. [Atlas](Atlas/) に `ID.webp` を1枚用意する。背景透過の **1408×704 px**、1区画は352×352 px。全方向の外接範囲をまとめて測り、同じ倍率・基準位置を維持する。個別に拡大すると旋回時の大きさが変わる。
3. 各項目のパスは `PC/` からの相対指定。フォルダー末尾には `/` を付け、ファイル名は半角英数字・ハイフン・下線・ピリオドにそろえる。リンク先の素材もコミット対象に含める。

| 位置 | 左端 | 2列目 | 3列目 | 右端 |
|---|---|---|---|---|
| 上段 | 0 北 | 1 北東 | 2 東 | 3 南東 |
| 下段 | 4 南 | 5 南西 | 6 西 | 7 北西 |

| 項目 | 入れる情報 |
|---|---|
| `id`・`name`・`number` | 固定IDは英小文字始まりの半角英小文字・数字・ハイフン。表示名と任意の番号。番号は `"01"` のように文字列で登録 |
| `group`・`edition`・`face` | グループのID、版名、上表の向きを0〜7で指定。新分類は `groups` にも追加し、既存5色から選ぶ |
| `role`・`motion`・`description`・`hint` | 呼び名、特徴的な動作、見どころ、補足。見出しは短く、紹介は2〜3文にまとめる |
| `keywords` | 別名や特徴の配列。ひらがな・カタカナ、全角・半角の差は検索時に吸収する |
| `keys`・`test`・`project` | 操作名と確認方法。実在してアクセスできる場合のみ `project.godot` のパスを添える |
| `video`・`source`・`sprite` | 各1組の `["短い表示名","パス"]`。順に動画、編集用データ、ゲーム素材が並ぶ |
| `placement` | 単体で配置できるシーンがあるときだけ指定。19番の例では `sprite` のZIPにあるプロジェクト・フォルダー・シーンを記録。ZIP直下のプロジェクト内にも同じ `id`、`name`、`number`、`placement` を持つ `catalog.json` を収めて照合する |
| `more` | 旧版、比較、別の操作動画、補助シート等の組を配列で指定。追加がなければ `[]` |

## 一覧・PDF・PC用図鑑を揃える

生成された個別ページと画像は直接書き換えず、登録データとテンプレートを直す。作業には Python 3.10以降、PyMuPDF、Node.js、Playwright の Chromium、日本語の明朝・ゴシック字体を使う。初版の描画は Linux、Noto CJK、Playwright 1.62.1、PyMuPDF 1.26.6。別の環境では改行位置も目視する。

以下はリポジトリ直下で動かす Bash の例。依存ツールが既にある環境で、図鑑を再生成する。Playwright 標準のブラウザー以外を使う場合は環境変数 `CHROMIUM` に実行ファイルのパスを指定する。

```bash
set -eu
d=PC/Characters
work="$(mktemp -d)"
python3 "$d/tools/build.py" --preview "$work/Hakobune.html"
unzip -q "$d/Viewer.zip" -d "$work/test"
cmp "$work/test/Hakobune.html" "$work/Hakobune.html"
node "$d/tools/check-viewer.cjs" "$work/test/Hakobune.html"
node "$d/tools/press.cjs" "$work/Hakobune.html" "$work/print"
python3 "$d/tools/linkpdf.py" "$work/print"
cp -R "$work/print/Cards" "$work/print/Plates" "$d/"
cp "$work/print/Cover.jpg" "$work/print/Book.pdf" "$d/"
python3 "$d/tools/audit.py"
```

- 目次は通常10体、過去作3体ごとに増える。通常枠の端数が1〜2体のときは直前の目次を6段にして収める。GitHubでは全員の個別ページとリンクを自動生成する。次のページを追加したら表紙、ページ送り、しおり、最終ページからの戻りも見る。
- 登録データに対応する各方向の目、装備、尾、煙を目視する。通常倍率のゲーム素材はリンク先で確認する。図鑑表示は閲覧向けに大きさを揃えてある。
- `audit.py` は手元のGit管理ファイルと図鑑にあるファイルを対象に、ページ、リンク、ZIP、しおりを検査する。Git管理外で図鑑の外に追加した素材は先に確認してステージする。送信後にGitHub側で最新版のPDFとZIPが開けるか確認する。
- 既存13体の見本を初めから作り直す必要はない。初版の取り出し方だけを知りたいときは [取得元と方位](Source/Verification.md) を使う。
