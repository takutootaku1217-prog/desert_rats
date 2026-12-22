# ハコ舟　｜　PC採用版

**港で旅を始める。水輪市ミナモを歩く。仲間と砂原の三種を、同じ画面で見比べる。**

![港と動く仲間を使った旅の入口。下段にミナモ、港の仲間帳、砂原の三種](PC/screenshots/start.jpg)

## PCで開く

1. [PC採用版をZIPで入手](https://github.com/takutootaku1217-prog/desert_rats/archive/refs/heads/hakobune-pc.zip)し、新しいフォルダーに**すべて展開**します。
2. Godot **4.7.2** の「インポート」から **[`PC/Hakobune/project.godot`](PC/Hakobune/project.godot)** を選び、初回の素材取り込み後に **F5** を押します。リポジトリ直下の `project.godot` は従来版の入口です。
3. 絵をクリックするか、下の数字キーで開きます。**F1** で旅の入口に戻れます。もう一度選ぶと、その起動中は中断した場面から続きます。

| キー | 行き先 | まず試すこと |
| --- | --- | --- |
| **1** | [本編](PC/screenshots/harbor.jpg) | 港で「4つの採集地へ」→ [旅の地図](PC/screenshots/route.jpg) → 出発。走行中は **I** で[舟内](PC/screenshots/cabin.jpg)、**O** で[外装](PC/screenshots/grassland.jpg) |
| **2** | [水輪市ミナモ](PC/screenshots/minamo.jpg) | クリックか **WASD** で歩く。**M** で[街の地図](PC/screenshots/town-map.jpg)から直接入店。木と果実は B で開始 |
| **3** | [港の仲間帳](PC/screenshots/friends.jpg) | **G** で5人の8方向、**W** で移動、**E** で仕事、**Z** で[黄色目の原画と立体版](PC/screenshots/yellow.jpg)を比較 |
| **4** | [砂原の三種](PC/screenshots/sand.jpg) | **G** で8方向、**Q** で待機、**W** で移動、**E** で固有動作。**F** で野外、**R** で[全周](PC/screenshots/turn.jpg) |

本編とミナモは所持品・通貨・保存データが独立しています。F1 は一時中断です。終了前に本編の進み具合を残すには、街や駅の「記録と保存」を使ってください。以前の試作のセーブをコピーする必要はありません。

## 鉱床の見分け方

「翡翠の谷」の**自由探索**に入ってください。川のそばの赤茶の筋が入った岩が鉄の岩です。品物のアイコンは舟の在庫欄などに表示します。現地では岩そのものを選び、**ネズ吉　集める**を押すと採掘と運搬が始まります。

| [鉄の岩にカーソルを置く](PC/screenshots/ore.jpg) | [採掘](PC/screenshots/mining.jpg) | [鉄鉱石 ×3 の入庫](PC/screenshots/deposit.jpg) |
| --- | --- | --- |
| ![鉄の岩](PC/screenshots/ore.jpg) | ![採掘中](PC/screenshots/mining.jpg) | ![舟の在庫](PC/screenshots/deposit.jpg) |

## 水輪市ミナモ

| [街の全景](PC/screenshots/minamo.jpg) | [交易商店と木立](PC/screenshots/canopy.jpg) |
| --- | --- |
| ![水輪市ミナモ](PC/screenshots/minamo.jpg) | ![商店前の木と果実](PC/screenshots/canopy.jpg) |

[商店の売買](PC/screenshots/shop.jpg) ・ [整備車庫の性能比較](PC/screenshots/garage.jpg) ・ [装甲をつけた後](PC/screenshots/armor.jpg)

## 港の5人と砂原の三種

| 黄色目、ピコル、パンチ、キャリーボット、エコボット | ザグラ、ハネリ、トゲラ |
| --- | --- |
| ![5人の8方向](PC/screenshots/friends.jpg) | ![3体のセル塗りB版](PC/screenshots/sand.jpg) |

港では **K** で仲間帳、**Y** で黄色目の原画と立体版を切り替えます。3体は観察用です。探索の敵配置、仲間の能力、戦闘ルールは変更していません。

[採用素材・保存場所・動作検証](PC/README.md)　／　[Godotプロジェクト](PC/Hakobune)　／　[素材検査](PC/checks/verify_art.gd)

このブランチは `hakobune-pc` です。既存の `main` と分け、PCで確認する版をここに置いています。掲載画像はすべて Godot の実行画面です。
