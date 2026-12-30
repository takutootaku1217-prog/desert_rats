# ハコ舟 ｜ 強化と回復のエフェクト

[**4種を動画で見る**　14.4秒・60fps](https://raw.githubusercontent.com/takutootaku1217-prog/desert_rats/hakobune-pc/PC/Art/BuffFX/Media/Four.mp4)　／　[**Godotで試す**　ZIP・43.5 MiB](https://raw.githubusercontent.com/takutootaku1217-prog/desert_rats/hakobune-pc/PC/Art/BuffFX/Godot.zip)

**本編への採用前の独立検証版です。** 黄色目の攻撃アップ、防御アップ、特殊強化、回復を同じタイミングで再生します。紫は身体の輪郭から煙と光が湧く「脈動する闘気」の最新版です。

[![黄色目の4種のエフェクト。左上は赤い二重矢印、右上は光煙の盾、左下は脈動する闘気、右下は癒しの結晶](Media/Four.jpg)](https://raw.githubusercontent.com/takutootaku1217-prog/desert_rats/hakobune-pc/PC/Art/BuffFX/Media/Four.mp4)

映像の前半は待機と持続回復、**7.2秒から**は8方向の歩行と単発回復です。各パートで発動から5.5秒後に解除し、余韻が消えるまで収録しました。5.5秒は確認画面だけの設定です。

## 編集する原画と再生処理

| 効果 | この版の特徴 | Grease Pencil 制作元 | 再生コード |
| --- | --- | --- | --- |
| 攻撃アップ | 大きな二重矢印から、小矢印と赤い闘気へ | [Opal](https://raw.githubusercontent.com/takutootaku1217-prog/desert_rats/hakobune-pc/PC/Art/BuffFX/Studio/Opal.zip) の `R_Attack`、`R_Heat`、`B_Attack` | [矢印の時間](Code/fx/Score.gd) ・ [配置](Code/opal/Space.gd) |
| 防御アップ | 斜めの反射と光煙を重ねた大盾から、2秒で小盾へ | [Opal](https://raw.githubusercontent.com/takutootaku1217-prog/desert_rats/hakobune-pc/PC/Art/BuffFX/Studio/Opal.zip) の `Defense`、`B_Defense`、`Surf`、`Cascade` | [光煙](Code/opal/Current.gdshader) ・ [反射](Code/tide/Sweep.gdshader) |
| 特殊強化 | 肩・腕・胴・脚から噴き出し、身体の前後を巡る紫の闘気 | [Pulse](https://raw.githubusercontent.com/takutootaku1217-prog/desert_rats/hakobune-pc/PC/Art/BuffFX/Studio/Pulse.zip) の `Pulse.blend`、17組・326枚の原画と露出表 | [脈動と作画](Code/pulse/Pulse.gd) ・ [輪郭の反射](Code/pulse/Contact.gdshader) |
| 回復 | 結晶が1回だけ浮上。全身の光は単発と持続で切替 | [Opal](https://raw.githubusercontent.com/takutootaku1217-prog/desert_rats/hakobune-pc/PC/Art/BuffFX/Studio/Opal.zip) の `Opal.blend` | [結晶](Code/opal/Jade.gdshader) ・ [上昇光](Code/opal/Life.gd) |

制作元は [**Opal.zip**　赤・青・緑](https://raw.githubusercontent.com/takutootaku1217-prog/desert_rats/hakobune-pc/PC/Art/BuffFX/Studio/Opal.zip) と [**Pulse.zip**　紫](https://raw.githubusercontent.com/takutootaku1217-prog/desert_rats/hakobune-pc/PC/Art/BuffFX/Studio/Pulse.zip) の2本です。Blender 4.3.2 で開けます。Opal の `work/source/`、Pulse の `Original/` に編集用のファイルがあります。Pulse の `Proofs/` では、煙の形と各コマの保持時間を一覧できます。

## 試遊する

1. [Godot.zip](https://raw.githubusercontent.com/takutootaku1217-prog/desert_rats/hakobune-pc/PC/Art/BuffFX/Godot.zip) を展開し、Godot 4.7.2 で `Hakobune-BuffFX/project.godot` を開きます。制作元のダウンロードは不要です。
2. **F5** で起動し、下のボタンで操作します。**Space** で停止、**← / →** でコマ送り、**R** で再発動、**F** で即時解除できます。
3. **W** で歩行、**Q / E** で方向転換、**C** で単発／持続回復、**H** で自動解除の有無を切り替えます。

[Code](Code/) は GitHub 上で読めるようにした再生コードの写しです。実行には画像、影、シェーダー、テストを含む **Godot.zip** を使います。[4種の呼び出し例](Code/gallery/Four.gd) では、赤・青・緑を [Opal](Code/opal/Opal.gd) に渡し、紫だけを **Pulse** で生成しています。Opal に残っている旧版の紫は呼び出しません。

## 保存時の確認

- 2026-12-30 に本編と分けて保存。既存2版から使った132ファイルは、元のデータとの SHA-256 一致を確認しました。ファイル別の対応は Godot.zip 内の `Origins.tsv` にあります。
- ZIPを新しい場所に展開して起動し、8方向 × 16歩行姿勢、8段階の闘気、回復の切替、長時間の持続、途中解除を検査しました。再検査のコマンドは同梱の README にあります。
- [ファイルの照合表](SHA256SUMS.txt) と [制作元9点の内訳](Studio/Index.tsv) を収録しました。Blender のキー数はレイヤー別の合計です。映像のフレーム数とは異なります。

[ハコ舟 PC版に戻る](../../README.md)
