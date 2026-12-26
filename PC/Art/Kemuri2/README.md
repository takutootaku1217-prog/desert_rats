# 31　ケムリウロ　｜　流動観察室

[**新旧を同じ時計で再生**](https://raw.githubusercontent.com/takutootaku1217-prog/desert_rats/hakobune-pc/PC/Art/Kemuri2/Media/Match.mp4)　・　[**煙の交代を 1/4 速で見る**](https://raw.githubusercontent.com/takutootaku1217-prog/desert_rats/hakobune-pc/PC/Art/Kemuri2/Media/Banks.mp4)　・　[**野外で見比べる**](https://raw.githubusercontent.com/takutootaku1217-prog/desert_rats/hakobune-pc/PC/Art/Kemuri2/Media/Twin.mp4)　・　[**解説 PDF**](https://raw.githubusercontent.com/takutootaku1217-prog/desert_rats/hakobune-pc/PC/Art/Kemuri2/Review.pdf)

[![左は39efde5のC、右は第2段階のC。同じ時刻の南西向き](Media/Match.jpg)](https://raw.githubusercontent.com/takutootaku1217-prog/desert_rats/hakobune-pc/PC/Art/Kemuri2/Media/Match.mp4)

**右が今回の改良版です。** 頭頂では煙が上がって内側へ返り、胴では手前を通って奥へ巻き込みます。尾は体から離れる向きに伸びます。紫の濃い筋の間から先に背景が見え、薄い部分が消える頃には別の流れが育っています。

比較元は [39efde5 の C](https://github.com/takutootaku1217-prog/desert_rats/tree/39efde5890076b20a6fb8dbbee78bf7ab5597f10/PC/Art/Kemuri)。8方向、7動作、目の基準点、カメラと元の絵を引き継ぎました。**本編から独立した観察室**です。ここで試した表現を本編やセーブには適用していません。

[**125条件の実測 CSV**](Checks/Overview.csv)　・　[**F5 で撮った8方向の原寸 PNG**](Media/Eight.png)　・　[移動の8方向](Media/Move.png)　・　[野外での8方向](Media/Walk8.jpg)　・　[操作の録画](https://raw.githubusercontent.com/takutootaku1217-prog/desert_rats/hakobune-pc/PC/Art/Kemuri2/Media/Play.mp4)

## 手元で試す

[**観察室だけを入手　Godot-31.zip**](https://raw.githubusercontent.com/takutootaku1217-prog/desert_rats/hakobune-pc/PC/Art/Kemuri2/Godot-31.zip)　・　[起動ガイド](Play.txt)　・　[操作の録画](https://raw.githubusercontent.com/takutootaku1217-prog/desert_rats/hakobune-pc/PC/Art/Kemuri2/Media/Play.mp4)

1. ZIP の中身をすべて新しい場所へ展開します。`Lab/Art` に入っている4個の ZIP は素材です。中の ZIP は展開しません。
2. [Godot 4.7.2](https://github.com/godotengine/godot-builds/releases/tag/4.7.2-stable) で [Lab/project.godot](Lab/project.godot) を開いて、取り込みが終わったら **F5**。Windows では公式の Godot 実行ファイルを [Run.cmd](Run.cmd) にドラッグしても開けます。Godot 本体は含みません。
3. 最初の画面で **P** を押して7動作を見ます。次に **1 → B** で待機中の二つの煙を追い、**F → C** でフィールドの同じ場所を左右に表示します。

| 画面 | 試すこと |
|---|---|
| **V**　新旧比較 | Tab で等倍と拡大、Z で明暗、Y で白い流路。左右で同じ姿勢・時計・方位を使います。 |
| **T**　3方式 | 同じ本体で、粒子中心の A、シェーダー中心の B、複合の C を比較。 |
| **G**　8方向 | 北から時計回りに表示。J で旧 C、K で改良 C。背を向けたときに目が隠れるかも確認できます。 |
| **B**　煙の交代 | 右側で頭頂・胴・尾を選択。両方、片方、色分け、選択部位だけを切り替えます。自動で 1/4 速になります。 |
| **L・O・U**　分解 | L で7層と5技術の有無を試します。O は一覧、U は30個の調整値。変更は調整用の表示に限定されます。 |
| **F**　野外 | WASD・矢印キーか地面のクリックで移動し、離すと尾が追いつきます。C で左右同時、X で地点、Tab で倍率、Home で定位置に戻ります。E は広域と固定背景、N は既存4体。 |
| **M**　負荷 | Enter で1・10・30・60体。I で軽量化、Tab で等倍と引きを切り替えます。 |

**1～7** は待機・移動・停止・攻撃・被弾・消失・再出現。消えたままのときは **7** を押します。**R** は自動で方向転換。**Q** は 1/4 速、**Space** は一時停止、**カンマ／ピリオド** は 1/30 秒ずつ戻す／進める操作です。**H** で操作部を隠し、**F1** で説明を開きます。

## 映像の見どころ

| Godot 実画面 | 注目箇所 |
|---|---|
| [新旧の C　24秒](https://raw.githubusercontent.com/takutootaku1217-prog/desert_rats/hakobune-pc/PC/Art/Kemuri2/Media/Match.mp4) | 南西の待機から7動作。約16秒で暗い背景に替わり、19秒付近で流路を重ね、最後は等倍。 |
| [3方式　20秒](https://raw.githubusercontent.com/takutootaku1217-prog/desert_rats/hakobune-pc/PC/Art/Kemuri2/Media/Three.mp4) | 約9秒で攻撃、約12秒で消失。動く範囲が粒子、表面、外形のどこまで届くかを比較。 |
| [8方向　25秒](https://raw.githubusercontent.com/takutootaku1217-prog/desert_rats/hakobune-pc/PC/Art/Kemuri2/Media/Rose.mp4) | 全方向で7動作を同時再生。続いて等倍と45度ずつの方向転換。 |
| [煙 A と煙 B　40秒](https://raw.githubusercontent.com/takutootaku1217-prog/desert_rats/hakobune-pc/PC/Art/Kemuri2/Media/Banks.mp4) | 頭頂・胴・尾の順。合成の強さが逆転するのは約3.5秒・15.9秒・28.1秒。34秒以降だけ橙と青緑に色分け。 |
| [7層の分解　11秒](https://raw.githubusercontent.com/takutootaku1217-prog/desert_rats/hakobune-pc/PC/Art/Kemuri2/Media/Pieces.mp4) | 左上から本体、頭、胴、尾、目、離煙、影。右下が合成結果。 |
| [河原で新旧比較　18秒](https://raw.githubusercontent.com/takutootaku1217-prog/desert_rats/hakobune-pc/PC/Art/Kemuri2/Media/Twin.mp4) | 1倍 → 2倍 → 3倍 → 0.5倍。約13秒から西へ移動し、停止。 |
| [野外と既存4体　30秒](https://raw.githubusercontent.com/takutootaku1217-prog/desert_rats/hakobune-pc/PC/Art/Kemuri2/Media/Field.mp4) | 初めの3.6秒は第1段階の固定背景。続いて本編由来の地形描画で、巨木の森から翡翠の河原へ。 |
| [操作の録画　72秒](https://raw.githubusercontent.com/takutootaku1217-prog/desert_rats/hakobune-pc/PC/Art/Kemuri2/Media/Play.mp4) | 起動したウィンドウへキーボード・マウス入力を送り、観察室を操作した記録。 |

上の7本は [撮影用の手順](Lab/Code/Flow/Index.gd) で Godot の表示を1コマずつ取得し、1280×720・30コマ毎秒で再生する動画です。実行速度は [負荷測定](Checks/README.md) で別途確認しています。白線は流路の設計を表すガイドです。画像から推定した移動の記録は [渦の計測](Checks/Compass/SW/Arcs.json) を参照してください。

## 何が変わったか

[![煙 A・B の受け渡しと合成の強さ](Media/Banks.jpg)](https://raw.githubusercontent.com/takutootaku1217-prog/desert_rats/hakobune-pc/PC/Art/Kemuri2/Media/Banks.mp4)

- **頭・胴・尾を別々に制御。** 南西の白い矢印を起点に立体の流路を作り、同じ8方向のカメラに投影。新しい渦にはそれぞれ2本の形状と寿命があります。頭頂の基準周期は3.82秒、胴は約4.86秒、尾は約3.12秒。位相を少しずつずらします。
- **クッキリした中心と薄い先。** 金の目とその周囲を保護し、外側だけ格子の頂点を大きく変形。煙の濃い筋と薄い部分で消える時間を変えました。移動・停止・攻撃・被弾・消失・再出現では、元のポーズに反応して渦も変形します。
- **二つの記号を区別。** T 画面の A/B/C は今回の技術の比較条件です。B 画面の「煙 A」「煙 B」は改良 C の各部で交互に育つ2本の煙です。前回の3方式は [元の観察室](../Kemuri/) に残してあります。

[![実地形で同じ位置の新旧を比較](Media/Twin.jpg)](https://raw.githubusercontent.com/takutootaku1217-prog/desert_rats/hakobune-pc/PC/Art/Kemuri2/Media/Twin.mp4)

## 多数表示での違い

M の **負荷** 画面で I を押すと軽量版になります。待機・移動で、個体ごとの渦と目を動かしながら、まとめて描画します。攻撃などのときは個別に戻ります。下の2枚は同じ時刻・向き・配置の待機です。画像を押すと原寸で開けます。

| 通常版・60体 | 軽量版・60体 |
|---|---|
| [![通常版](Media/Full60.jpg)](Media/Full60.jpg) | [![軽量版](Media/Light60.jpg)](Media/Light60.jpg) |

描画負荷は [同一背景での一覧](Checks/Performance/Tables.md) と [野外を含む画面別の実測](Checks/Screens/Screens.md) に分けました。Linux のソフトウェア描画で測定しました。60体の移動は通常版で 6.6 FPS、軽量版で 27.9 FPS でした。操作動画の画面内に出る FPS は収録中の参考値です。別途、[Windows 版の起動・操作](Checks/Wine/) と書き出し版を Wine で確認しました。Windows 実機と実 GPU での負荷は未確認です。

## 検証と制作元

[画質と負荷の結果](Checks/README.md)　・　[複数表示の表](Checks/Performance/Tables.md)　・　[制作手順書](Studio/README.md)　・　[渦の Blender 原本](Studio/Ink.blend)　・　[旧本体の制作元](../Kemuri/Studio/)　・　[共通設定](Lab/Current/Stream.json)

形・色の根拠は依頼に添付された図鑑31番と白い矢印の画像、および指定コミットの実素材です。Notion のキャラクター資料と図鑑画像は確認しましたが、31番の採用原画単体は特定できませんでした。他作品のモデルやテクスチャは使っていません。炎・霧・水は同じ形を使った調整例です。
