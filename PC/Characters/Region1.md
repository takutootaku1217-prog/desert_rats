# 第1地域・野生生物16種（独立検証版）

[← キャラクター図鑑](README.md)　・　[制作元の移管台帳](Source/Region1/manifest.json)

**登録状況：16体の確認画像33枚を登録済み。編集原本・透過ゲーム素材は移管待ち。採用判断・本編統合は未実施。**

制作担当の2026年12月31日（日本時間）の完了報告をもとに、新規10体と前回6体の追加・修正をまとめる。採用判断、本編への統合、戦闘・テイム設定は未実施。既存図鑑の番号とは別系列なので、固有IDは `region1-` を付け、ザグラ・ハネリ・トゲラ等と混同しない。

## 全体図鑑

![第1地域の野生生物16種](Source/Region1/Review/Phone16.jpg)

## 個体一覧

| 番号 | 個体 | 版 | 動作・備考 | 制作元の配布ファイル名（未移管） | 確認画像 |
|---|---|---|---|---|---|
| 01 | ツノハナジカ | 新規制作 | 待機・移動・固有動作ほか（確認画像あり） | `01_stag.zip` | [8方向](Source/Region1/Review/01_Views.jpg) ・ [モーション](Source/Region1/Review/01_Actions.jpg) |
| 02 | こだまのきりかぶ | 既存原本継承・追加動作差分 | 待機・移動・固有動作ほか（確認画像あり） | `02_stump.zip` | [8方向](Source/Region1/Review/02_Views.jpg) ・ [モーション](Source/Region1/Review/02_Actions.jpg) |
| 03 | ハナノヨウセイ | 既存原本継承・追加動作差分 | 待機・移動・固有動作ほか（確認画像あり） | `03_bloom.zip` | [8方向](Source/Region1/Review/03_Views.jpg) ・ [モーション](Source/Region1/Review/03_Actions.jpg) |
| 04 | モグラモドキ | 既存原本継承・追加動作差分 | 待機・移動・固有動作ほか（確認画像あり） | `04_mole.zip` | [8方向](Source/Region1/Review/04_Views.jpg) ・ [モーション](Source/Region1/Review/04_Actions.jpg) |
| 05 | ハチミツバチ | 新規制作 | 待機・移動・固有動作ほか（確認画像あり） | `05_bee.zip` | [8方向](Source/Region1/Review/05_Views.jpg) ・ [モーション](Source/Region1/Review/05_Actions.jpg) |
| 06 | テントウムシ | 新規制作 | 待機・移動・固有動作ほか（確認画像あり） | `06_lady.zip` | [8方向](Source/Region1/Review/06_Views.jpg) ・ [モーション](Source/Region1/Review/06_Actions.jpg) |
| 07 | ミドリマイマイ | 新規制作 | 触角の収縮、腹足の波による逃走。攻撃なし。 | `07_snail.zip` | [8方向](Source/Region1/Review/07_Views.jpg) ・ [モーション](Source/Region1/Review/07_Actions.jpg) |
| 08 | ハルアオムシ | 新規制作 | 驚き・体節のうねりによる逃走。攻撃なし。 | `08_larva.zip` | [8方向](Source/Region1/Review/08_Views.jpg) ・ [モーション](Source/Region1/Review/08_Actions.jpg) |
| 09 | キノミハリネズミ | 新規制作 | 待機・移動・固有動作ほか（確認画像あり） | `09_hedge.zip` | [8方向](Source/Region1/Review/09_Views.jpg) ・ [モーション](Source/Region1/Review/09_Actions.jpg) |
| 10 | キノコノコ | 新規制作 | 待機・移動・固有動作ほか（確認画像あり） | `10_cap.zip` | [8方向](Source/Region1/Review/10_Views.jpg) ・ [モーション](Source/Region1/Review/10_Actions.jpg) |
| 11 | イワゴーレム | 既存原本継承・追加動作差分 | 両拳を頭上に振り上げ、同時に振り下ろす。旧片手攻撃を保存。 | `11_golem.zip` | [8方向](Source/Region1/Review/11_Views.jpg) ・ [モーション](Source/Region1/Review/11_Actions.jpg) |
| 12 | ハネウサギ | 既存原本継承・追加動作差分 | 待機・移動・固有動作ほか（確認画像あり） | `12_hare.zip` | [8方向](Source/Region1/Review/12_Views.jpg) ・ [モーション](Source/Region1/Review/12_Actions.jpg) |
| 13 | キノコグモ | 既存原本継承・追加動作差分 | 待機・移動・固有動作ほか（確認画像あり） | `13_spider.zip` | [8方向](Source/Region1/Review/13_Views.jpg) ・ [モーション](Source/Region1/Review/13_Actions.jpg) |
| 14 | ヒカリバチ | 新規制作 | 待機・移動・固有動作ほか（確認画像あり） | `14_lantern.zip` | [8方向](Source/Region1/Review/14_Views.jpg) ・ [モーション](Source/Region1/Review/14_Actions.jpg) |
| 15 | クイシンカズラ | 新規制作 | 根を固定し、茎の伸縮・口・舌を使う。 | `15_vine.zip` | [8方向](Source/Region1/Review/15_Views.jpg) ・ [モーション](Source/Region1/Review/15_Actions.jpg) |
| 16 | コケガメ | 新規制作 | 待機・移動・固有動作ほか（確認画像あり） | `16_tortoise.zip` | [8方向](Source/Region1/Review/16_Views.jpg) ・ [モーション](Source/Region1/Review/16_Actions.jpg) |

## 報告された制作・検証内容

- 16種・現行モーション124種・制御ボーン384本・本体と影19,936組・現行シート408枚・演出／小道具6,624枚。全方向読込エラー0件、配布ZIP19個の整合性合格（制作担当報告。移管先では未検証）。
- イワゴーレムの新しい攻撃は20〜21コマで同時接地。ミドリマイマイ・ハルアオムシは非攻撃・逃走。既存6体の初版は差分と別に保護されていると報告。
- Godot 4.7.2独立検証版。全16体の比較と、既存3体を含む19体比較。スマートフォン実機の性能未確認。

## 確認画像の保存

- 全体図鑑1枚、個体別8方向16枚、動作確認16枚を制作元から回収し、JPEGとして保存。
- [確認画像フォルダ](Source/Region1/Review/) ・ [保存ファイルのSHA-256](Source/Region1/Review/SHA256SUMS.txt)
- JPEGはレビュー用であり、透過スプライト・Blender原本ではない。元の制作物のSHA-256は未取得。

## 移管待ちの成果物

- `Region-Studio.zip`（124 MB）：全16体のBlender編集原本・リグ・既存6体の保護原本・差分・再生成手順。
- `Region-Review.zip`（188 MB）：個体別・全体比較動画、8方向、動作画像。
- `Region-Godot.zip`（1.26 GB）：全16体・既存3体の独立検証版。
- `SHA256SUMS.txt`、`DELIVERY.md`：照合値・初版と差分の対応表。

原本・透過素材を取得でき次第、ハッシュ・内容・版を照合して追加する。正式な `catalog.json`・PDF・PC用図鑑は実素材確認後に更新する。既存項目や本編には手を加えない。
