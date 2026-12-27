# 図鑑19　カミクモを配置する

[図鑑の個体ページ](../../Profiles/kamikumo.md)　・　[配置用 ZIP](https://raw.githubusercontent.com/takutootaku1217-prog/desert_rats/hakobune-pc/PC/Characters/Source/Kamikumo/Place-19.zip)　・　[Godot の動作を見る](https://raw.githubusercontent.com/takutootaku1217-prog/desert_rats/hakobune-pc/PC/Characters/Media/Place-19.mp4)

**配置には Place-19.zip だけを使います。** 図鑑の [catalog.json](../../catalog.json) で `id` が `kamikumo` の項目を取り出すと、`placement` に ZIP、コピー先、起動シーン、方位、雲頂、動作の情報があります。図鑑の検索欄では「19」「カミクモ」「かみくも」「Kamikumo」を使えます。

## Godot で使う

1. ZIP を展開し、`Kamikumo19/kamikumo` フォルダーを、配置先の `project.godot` と同じ階層へコピーします。既存の同名素材は上書きせず、必要なら別の階層を使えます。
2. インポート後、`res://kamikumo/Kamikumo.tscn` を配置したい2Dシーンへドラッグします。足元が原点です。初期表示は南向きの C1「ひと筋」。インスペクターで `direction`、`crown`、`phase` などを変えられます。
3. 単独で見るには `Kamikumo19/project.godot` を Godot 4.7.2 で開いて F5。クリックで位置を指定し、矢印で移動、Q・E で向き、G で8方向、1〜3 で雲頂、Z で倍率、スペースで落雷、H で被弾、X で消失・再出現です。

```gdscript
const KAMIKUMO = preload("res://kamikumo/Kamikumo.tscn")

func place_kamikumo(parent: Node2D, ground: Vector2):
    var actor = KAMIKUMO.instantiate()
    actor.position = ground
    actor.direction = 4
    actor.crown = 1
    parent.add_child(actor)
    return actor
```

- 北から時計回りに 0〜7。南は 4、南西は 5。向きは `set_facing(velocity)` からも設定できます。C2 は「二重の波」、C3 は「薄い枝分かれ」です。3案を同じ個体の選択肢として保存しました。
- `set_walking(true)` で歩き、`set_walking(false)` で停止して待機に戻ります。移動座標は親が更新します。落雷は `play(&"strike")`、被弾は `play(&"hit")`、消失は `play(&"disappear")`、再出現は `play(&"reappear")` です。
- このシーンは見た目と動作を担当します。戦闘判定、出現条件、能力値、AI、保存処理は本編側の設計対象です。本編への組み込みは保留しています。エクスポートする際は動的に読む `kamikumo/art` 全体を含めます。

## 素材と再生成

| ファイル | 内容 |
|---|---|
| [Place-19.zip](Place-19.zip) | 配置用シーン、GDScript、シェーダー、全身用素材、独立した草地の確認画面 |
| [Smoke-19.zip](Smoke-19.zip) | 3案の全身透過 PNG 24枚、煙12種の静止画とアニメーション WebP |
| [Kamikumo-C.blend](Kamikumo-C.blend) | Blender 4.3.2 用。雲頂3種と共通部分。1案93本、重複を除き123本の煙 |
| [Rebake-19.zip](Rebake-19.zip) | Blender 原本の読み戻し、演算コード、元の流向と補間80枚、内雲の合成素材。再生成手順は同梱の README |
| [雲頂の比較](../../Media/Kamikumo.mp4) | 12秒。前のCとC1〜C3、正面・南西・背面 |
| [配置の動作](../../Media/Place-19.mp4) | 38秒。配置と7動作、3案、縮尺を確認。13.2秒から24.6秒間は全8方向を同時再生 |

配置版では煙の形状を Blender の25段階のシェイプキーから再描画し、方向ごとに72コマにまとめています。外煙は4.76秒を基本にフレーム間を補間し、放電、足、目、離れ煙をそれぞれの時計で動かします。雲頂の比較動画と配置版では外煙の周期が異なります。

## 登録と照合　2026年12月27日

対象は `hakobune-pc` の `PC/Characters`。開始時の図鑑と更新先 `6475df75ef367f59726c4505c9789d98ec211712` の図鑑が同じことを確認。図鑑原画、野生生物の制作手順、流体・気体型の手順書第17章と追補を参照しました。C1 は表示の初期値で、C2・C3 も同じ19番として選択できます。

- Linux、Godot 4.7.2 互換レンダラーで別の空プロジェクト内の `data/kamikumo` にコピーし、3案 × 8方向 × 7動作の描画と消失後の透明化を確認。録画は配置用 ZIP を再展開したプロジェクトにキー・クリックと移動アクションを入力し、30fpsで撮影しました。固定フレームレートの確認映像で、性能測定値には使いません。
- 配布する Blender 原本を開き、123本、3,075キー、3,627件の再生時刻を照合。再生成 ZIP を展開し直して南向きの3枚と図鑑用8方向シートを再構築し、同梱データと一致しました。
- 再生成と配置用の各 ZIP に SHA256SUMS.txt を収録。[配布物の照合値](SHA256SUMS.txt) はこのフォルダーを起点とします。
