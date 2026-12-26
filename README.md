# ハコ舟　｜　PC採用版

[**キャラクター図鑑**](PC/Characters/README.md)　・　[スマホで見るPDF](https://raw.githubusercontent.com/takutootaku1217-prog/desert_rats/hakobune-pc/PC/Characters/Book.pdf)　・　[PCで向きを変える図鑑](https://raw.githubusercontent.com/takutootaku1217-prog/desert_rats/hakobune-pc/PC/Characters/Viewer.zip)

[**PC採用版をダウンロード**](https://github.com/takutootaku1217-prog/desert_rats/archive/refs/heads/hakobune-pc.zip)　・　[**アオガミオオカミの動画**](https://raw.githubusercontent.com/takutootaku1217-prog/desert_rats/hakobune-pc/PC/Art/Sand/Example/Media/Aogami.mp4)　・　[旅と街の試遊動画](https://raw.githubusercontent.com/takutootaku1217-prog/desert_rats/hakobune-pc/PC/screenshots/Trial-Wine.mp4)　・　[実画面](PC/screenshots)

港で旅を始める。水輪市ミナモを歩く。仲間と砂原の三種、風の匂いを追う森の狼を、同じ入口から見比べる。

![旅の入口。下段にミナモ、港の仲間帳、砂原の三種、アオガミオオカミ](PC/screenshots/five.jpg)

## PCで開く

1. 上の ZIP を新しいフォルダーに**すべて展開**します。Windows 用の Godot **4.7.2** を使います。
2. **すぐに遊ぶ場合**　手元の `Godot_v4.7.2-stable_win64.exe` を [`PC/Play-Windows.cmd`](PC/Play-Windows.cmd) にドラッグします。初回は画像の取り込みを待ってください。次回からダブルクリックで開きたい場合は、公式の Godot 実行ファイルを `PC` フォルダーに置けます。
3. **編集する場合**　Godot の「インポート」から [`PC/Hakobune/project.godot`](PC/Hakobune/project.godot) を選び、取り込み後に **F5** を押します。リポジトリ直下の `project.godot` は従来版の入口です。

[Godot 4.7.2 公式配布ページ](https://github.com/godotengine/godot-builds/releases/tag/4.7.2-stable) から入手する場合は、Windows 版の ZIP も展開してから使います。Godot 本体はこのリポジトリに含めていません。

ゲームが開いたら、絵をクリックするか下の数字キーで行き先を選びます。**F1** で旅の入口に戻れます。同じ起動中なら、選び直すと中断した場面から続きます。

| キー | 行き先 | まず試すこと |
| --- | --- | --- |
| **1** | [本編](PC/screenshots/harbor.jpg) | 港で「4つの採集地へ」→ [旅の地図](PC/screenshots/route.jpg) → 出発。走行中は **I** で[舟内](PC/screenshots/cabin.jpg)、**O** で[外装](PC/screenshots/grassland.jpg) |
| **2** | [水輪市ミナモ](PC/screenshots/minamo.jpg) | クリックか **WASD** で歩く。**M** で[街の地図](PC/screenshots/town-map.jpg)から直接入店。木と果実は B で開始 |
| **3** | [港の仲間帳](PC/screenshots/friends.jpg) | **G** で5人の8方向、**W** で移動、**E** で仕事、**Z** で[黄色目の原画と立体版](PC/screenshots/yellow.jpg)を比較 |
| **4** | [砂原の三種](PC/screenshots/sand.jpg) | **G** で8方向、**Q** で待機、**W** で移動、**E** で固有動作。**F** で野外、**R** で[全周](PC/screenshots/turn.jpg) |
| **5** | [アオガミオオカミ](PC/Art/Sand/Example/) | **G** で[8方向](PC/Art/Sand/Example/Media/Eight.jpg)、**W** で歩行、**E** で匂いを追う。**F** で森へ、**R** で96コマの全周 |

本編とミナモは所持品・通貨・保存データが独立しています。F1 は一時中断です。終了前に本編の進み具合を残すには、街や駅の「記録と保存」を使ってください。以前の試作のセーブをコピーする必要はありません。

## 図鑑31　ケムリウロの観察室

### 第2段階　煙の流れと形を見比べる

[**試作用 ZIP**](https://raw.githubusercontent.com/takutootaku1217-prog/desert_rats/hakobune-pc/PC/Art/Kemuri2/Godot-31.zip)　・　[新旧の比較](https://raw.githubusercontent.com/takutootaku1217-prog/desert_rats/hakobune-pc/PC/Art/Kemuri2/Media/Match.mp4)　・　[F5 の操作録画](https://raw.githubusercontent.com/takutootaku1217-prog/desert_rats/hakobune-pc/PC/Art/Kemuri2/Media/Play.mp4)　・　[8方向の原寸画像](PC/Art/Kemuri2/Media/Eight.png)　・　[実測結果](PC/Art/Kemuri2/Checks/)　・　[動画と制作元](PC/Art/Kemuri2/)

頭は上へ巻き、胴では二つの渦が交代し、尾は外に伸びます。ZIP をすべて展開して、Godot 4.7.2 で `Kemuriuro-31/Lab/project.godot` を開き **F5**。**P** で7動作、**G** で8方向、**F → C** で野外比較、**M → I** で軽量表示を試せます。PC 版本編と独立して動きます。

[![ケムリウロの流動観察室。左が旧 C、右が改良 C](PC/Art/Kemuri2/Media/Match.jpg)](https://raw.githubusercontent.com/takutootaku1217-prog/desert_rats/hakobune-pc/PC/Art/Kemuri2/Media/Match.mp4)

### 第1段階　旧版の観察室

[**3方式の同時再生**](https://raw.githubusercontent.com/takutootaku1217-prog/desert_rats/hakobune-pc/PC/Art/Kemuri/Media/Compare.mp4)　・　[**8方向の動き**](https://raw.githubusercontent.com/takutootaku1217-prog/desert_rats/hakobune-pc/PC/Art/Kemuri/Media/Directions.mp4)　・　[図解と実測](PC/Art/Kemuri/Review.pdf)　・　[制作手順と立体モデル](PC/Art/Kemuri/Studio/)

[![紫の煙の奥で目が光る、ケムリウロの拡大と等倍](PC/Art/Kemuri/Media/Cover.jpg)](PC/Art/Kemuri/)

この1体は[独立した試作](PC/Art/Kemuri/)です。展開した ZIP から **`PC/Art/Kemuri/Lab/project.godot`** を Godot 4.7.2 で開いて F5。**V → R** で7動作を比較し、**G** で8方向、**F** で森に移動します。PC版の入口と本編のセーブは従来どおりです。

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

## 風の匂いを追う森の狼

![アオガミオオカミ。左に拡大した姿、右に同じ瞬間の等倍表示](PC/Art/Sand/Example/Media/StartWolf.jpg)

[4秒で一周見る](https://raw.githubusercontent.com/takutootaku1217-prog/desert_rats/hakobune-pc/PC/Art/Sand/Example/Media/Aogami-360.mp4)　・　[図鑑と8方向](PC/Art/Sand/Example/Media/Fieldbook.jpg)　・　[三種と等倍で比較](PC/Art/Sand/Example/Media/Comparison.png)　・　[制作手順と検証](PC/Art/Sand/Example/)　・　[Blender制作元](PC/Art/Sand/Example/aogami.blend)

## 港の5人と砂原の三種

| 黄色目、ピコル、パンチ、キャリーボット、エコボット | ザグラ、ハネリ、トゲラ |
| --- | --- |
| ![5人の8方向](PC/screenshots/friends.jpg) | ![3体のセル塗りB版](PC/screenshots/sand.jpg) |

港では **K** で仲間帳、**Y** で黄色目の原画と立体版を切り替えます。砂原の三種とアオガミオオカミは観察用です。探索の敵配置、仲間の能力、戦闘ルールは変更していません。

[採用素材・保存場所・動作検証](PC/README.md)　／　[Godotプロジェクト](PC/Hakobune)　／　[素材検査](PC/checks/verify_art.gd)　／　[砂原の三種・制作手順書](PC/Art/Sand/)

このブランチは `hakobune-pc` です。既存の `main` と分け、PCで確認する版をここに置いています。このページのスクリーンショットは Godot の実行画面です。アオガミオオカミの動画は Linux の Godot 4.7.2 で、旅と街の動画は行き先が4つの時点の Windows x64 版を Linux の Wine で操作しました。Windows 11 実機での動作は未確認です。
