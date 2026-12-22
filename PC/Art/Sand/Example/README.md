# 23　アオガミオオカミ　｜　風の匂いを追う森の狼

[操作動画](https://raw.githubusercontent.com/takutootaku1217-prog/desert_rats/hakobune-pc/PC/Art/Sand/Example/Media/Aogami.mp4)　・　[原画に近い角度の透過PNG](Media/Aogami.png)　・　[前回の三種と等倍で比較](Media/Comparison.png)　・　[Blender制作元](aogami.blend)　・　[画風の手順書](../)

![図鑑の角度と8方向。大きな絵は西から少し手前を向いた253度](Media/Fieldbook.jpg)

依頼時の呼び名を採用しました。添付図鑑の表記は「23 アオカゼオオカミ」です。上は編集可能な立体から描き出した絵を並べた図版です。添付された図鑑の他の個体は作っていません。

## まず動かしてみる

Godot **4.7.2** で [PC/Hakobune/project.godot](../../../Hakobune/project.godot) を開き、**F5 → 5** で観察室へ。4 は以前の三種です。Windows で [PC/Play-Windows.cmd](../../../Play-Windows.cmd) を使う方法もあります。確認版の単体プロジェクトでは F5 で直接ここが開きます。

**動画の見どころ**　[54秒の操作映像](Media/Aogami.mp4) は Linux 上の Godot を実際に起動し、キーとマウスで操作した記録です。約8秒で8方向、24秒で全周、31秒で野外に切り替わります。終盤で同じ姿勢の影を消し、前足の高さを確認できます。

![拡大と等倍が同じ時刻を示すGodot実画面](Media/StartWolf.jpg)

| 見たいこと | 操作 |
| --- | --- |
| 立体感と後ろ姿 | **G** で8方向。**Tab** で通常倍率と拡大を切り替え。絵をクリックするとその向きで拡大 |
| 図鑑と実表示の差 | **Z** で拡大。右上の景色を押すと **F** と同じ野外。**M** で巨樹の森床、草地、翡翠の谷を順に表示 |
| 動き | **P** 基本、**Q** 待機、**W** 歩行、**E** 匂いを追う。野外では実際の歩幅で前進し、端で向きを変えて戻る。図鑑と一覧では定位置で観察 |
| 全周と任意の向き | **R** で96コマの回転。左右ドラッグで角度を調整。**1** が北で **2～8** は時計回り。**← →** で隣の方位へ |
| コマを確かめる | **Space** で停止と再開、**, .** で1コマ戻る・進む。**T** で4分の1速、**Home** で先頭へ |
| 影や表示を比べる | **S** で影、**D** で砂、**H** で操作欄を切り替え。**Esc** で表示を戻す。PC採用版は **F1** で旅の入口へ |

![Godotで8方向を同時表示](Media/Eight.jpg)

**見どころ**　西で鼻先と背の線、北西で耳と毛束の境目、真北で尾の淡色を見ます。E では先に耳を返し、右前足を上げ、鼻を二度ひくつかせます。毛先と尾は頭より遅く動きます。足が着くコマを S で比べてください。

| 固有動作 | 同じコマで影を消した表示 |
| --- | --- |
| ![匂いを追う](Media/Scent.jpg) | ![本体だけ](Media/NoShadow.jpg) |

## 原画から決めたこと

- 図鑑の左向きの小さな姿から、低い鼻先、細長い琥珀色の目、後ろへなびく青緑のたてがみ、濃い胴と淡い脚、明るい房のある尾を取りました。
- 背面の毛の生え方、裏側の脚、尾の明色の回り込みは今回補った形です。足の運びと固有動作は「風の匂いを追う」という説明を動きにした提案です。
- 最初の造形で後脚が胴に重なり、横から見ると奥の足が読みにくくなりました。足首の位置、耳の幅、首の毛束の隙間、尾の傾きを調整し、頭を上げても付け根が離れないようにしました。

| 初期の試し描き | 5回目の形の確認 | 最終の図鑑向け出力 |
| --- | --- | --- |
| ![初期](Media/Fit-01.png) | ![中間](Media/Fit-05.png) | ![決定した形](Media/Aogami.png) |

前二つは方位251°の試し描き、最後は253°の高精細版です。作業段階を追うための画像です。通常倍率の差は下の同一条件で比較できます。

![上からザグラ、ハネリ、トゲラ、アオガミオオカミ。いずれも1ピクセル等倍で描いた比較用図版](Media/Comparison.png)

## 編集するときに開く場所

| 変更したい箇所 | 制作元・作業内容 |
| --- | --- |
| 形状 | [aogami.blend](aogami.blend) の各メッシュまたは [model/aogami.py](model/aogami.py)。描画用の部品は308個。鼻先、まぶた、耳、たてがみ、後脚、尾にも厚みがあります |
| 動かす関節 | Blender の **POSE • Aogami** を選択しポーズモードへ。29本のボーンに焼き込み済み。ボーンが隠れているときはオーバーレイを表示。動きの設計は [motion.py](model/motion.py)、接続は [rig.py](model/rig.py) |
| 毛色と毛並み | [model/pigment.txt](model/pigment.txt) と [rebuild/pigment.txt](rebuild/pigment.txt) の末尾。色名と並びを揃える。モデルの材質スロット名は維持。[parts.py](rebuild/parts.py) で部位を分け、[marks.py](rebuild/marks.py) で筆跡を立体に固定 |
| セル塗りと輪郭 | [gouache.h](rebuild/gouache.h) と [outline.inc](rebuild/outline.inc)。根元の藍、先端の黄緑、頬と胴の重なりを調整。Bの材質別の陰影を維持。Blenderの標準画面は形状確認用です |
| 足元と位置 | [shade.h](rebuild/shade.h) で足裏の接地と左上光の投影、[mapping.py](qa/mapping.py) で移動距離と着地時の砂。砂・影を本体PNGには入れません |
| ゲーム側 | [表示と入力](../../../Hakobune/dunes/aogami/room.gd)、[画像の読み出し](../../../Hakobune/dunes/aogami/book.gd)、[画面構成](../../../Hakobune/dunes/aogami/folio.gd)。編集時は複製先を使い、本編の原本を置換しません |

### 角度とコマ表

平行投影、俯角 **34.3721279°**。後ろ姿が北0°、右が東90°、手前が南180°、左が西270°です。左右は同じ立体を独立に投影しています。全方向・全動作で原点は正方形セルの左上から **(0.5, 628 / 896)**。足元の影は本体幅の **1472 / 896** 倍で同じ原点に置きます。

| 動作 | Blenderのフレーム | 出力 | 1周期 |
| --- | --- | --- | --- |
| 基本 | 1 | 8方向各1 | 静止 |
| 待機 | 50～65 | 8方向各16 | 2.56秒 |
| 歩行 | 2～17 | 8方向各16 | 1.04秒 |
| 匂いを追う | 18～49 | 8方向各32 | 2.56秒 |
| 全周回転 | 66～161 | 3.75°ずつ96 | 4秒 |

Blenderの24 fpsのタイムラインは**ポーズの保管順**です。実際の再生速度は [Clips.csv](Tables/Clips.csv) と [tracks.json](Tables/tracks.json) に従います。固有動作は1回分を観察室で繰り返します。全周は基本姿勢を投影し直した鑑賞用です。8方向に96角度分の動作は持たせていません。

歩行1周期の移動量は896基準で188.034、通常表示で約34.42 px。北・南の投影距離はこれに0.56456555を掛けます。書き出し時に水平移動を取り除き、野外で同じコマの距離を一度だけ足しています。歩幅や支持脚を変更する場合は [motion.py](model/motion.py) で接地指定も直し、モデルを再生成します。Blenderだけで足を動かした場合は内部テキスト `samples.json` の接地情報とずれないか確認します。

### 透過PNGの使い方

[Sheets](Sheets/) に本体と影を分けた28枚、[Tables](Tables/) に方位・動き・歩幅・着地・[616コマの参照表](Tables/aogami_Frames.csv)があります。行・列は0始まり。シートの寸法と絵の順番は同梱の JSON にも記載しました。

| 保存名の一部 | セル | 読み取り方 |
| --- | --- | --- |
| `dot` / `shadow` | 本体164、影192 | 基本の横一列は北から時計回り。動作は上から8方向、左から16コマ。固有の後半は `act1` |
| `hd_pose` / `hd_shadow_pose` | 各896 | 北から時計回りに4列×2段 |
| `hi_idle` / `hi_move` / `hi_act` | 512 | 上から8方向、左から8コマずつ。高精細動作の影には独立した192の絵を使う |
| `turn` / `turn_shadow` | 本体640、影192 | 各4枚。1枚に6列×4段。左上から右、次の段へ |

**例**　南西の固有動作の17コマ目は `act_SW_16`。通常倍率は `aogami_dot_act1.png` の行5・列0、影は `aogami_shadow_act1.png` の同じ位置。拡大は `aogami_hi_act2.png` の行5・列0です。

## 再現・検査

リポジトリの `PC/Art/Sand/Example` で実行します。PCで見るだけなら Godot だけで足ります。

**狼だけのプロジェクトを作る**　リポジトリを取得後、Python 3 で次の行を実行します。既存のフォルダーを指定すると中止します。生成先の `project.godot` を開いて F5。ゲーム用の24ファイルをPC版からコピーし、初期画面と保存領域、書き出し時のファイル名を分けます。

```sh
python3 standalone/assemble.py ../Aogami-Only
```

Windows では `python3` を `py -3` に置き換えられます。[作成スクリプト](standalone/assemble.py) はリポジトリ内のPC採用版を参照します。素材だけを収録した制作キットを使う場合は、単体版で確認してください。

```sh
# 原寸の個別PNGを新しいディレクトリへ抽出
godot --headless -s "$PWD/rebuild/split.gd" -- "$PWD/Sheets" "$PWD/separate"
python3 qa/pixels.py separate

# PC版の画像・動作・入力を検査
godot --headless --path ../../../Hakobune --import
godot --headless --path ../../../Hakobune -s "$PWD/qa/verify.gd"
```

`qa/pixels.py` には Python 3 と Pillow が必要です。元の書き出し1,760枚のRGBAと全画素を比較します。図鑑用の253°の本体と影は別に [Media](Media/) に保管しています。

立体からの再生成は Linux で確認。Blender 4.3.2、Python 3、NumPy、Pillow、C++17、OpenMP、Embree 4のヘッダーと `libembree4.so.4`、zlib、`libwebp.so.7`、Godot 4.7.2 を使います。コマンドごとに**まだ存在しない出力先**を渡します。次の3行は用途別で、実行するのは1つです。

```sh
bash build.sh ../test-source --verify  # 同梱の立体と生成した立体の形状・動きを照合して描画
bash build.sh ../test-blend            # 作業コピーで編集した aogami.blend を描画
bash build.sh ../test-model --sculpt   # 造形や動作スクリプトを編集した場合はモデルごと再生成
```

[build.sh](build.sh) は `game` に通常表示・一覧・閲覧用のデータと動作表、`render/B/Plates/aogami` にシート、`output/Tables` に対応表、`book` に図鑑用の透過画像を書きます。試すときは複製した観察室の `dunes/aogami` に `game` 以下の4ファイルを相対位置ごと移します。`aogami.zip` は観察室が直接読む拡大用データです。そのまま置いてください。

**検査資料**　[メッシュの接続](Checks/joins.json)　・　[足裏と関節](Checks/aogami.bounds.json)　・　[影と余白](Checks/raster.json)　・　[検証結果と注意点](Checks/README.md)
