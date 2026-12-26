# 舟内の仲間と翡翠の谷

[← キャラクター図鑑](./)　・　[港の5人](../screenshots/friends.jpg)　・　[PC版の起動方法](../../README.md)

ここはPC版で使っている絵を直接見るための索引です。図鑑の個別ページを作ったキャラクターとは別に、舟内の横向きの絵や現地の仲間、谷の生物を探せます。

## 舟内の仲間

| 名前 | 表情 | 動作 |
|---|---|---|
| ネズ吉 | ![ネズ吉の表情](../Hakobune/assets/crew_side/grey_faces.png) | [横向き](../Hakobune/assets/crew_side/grey.png) |
| チュー太 | ![チュー太の表情](../Hakobune/assets/crew_side/tan_faces.png) | [横向き](../Hakobune/assets/crew_side/tan.png) |
| モモ | ![モモの表情](../Hakobune/assets/crew_side/pink_faces.png) | [横向き](../Hakobune/assets/crew_side/pink.png) |

[舟内の実画面](../screenshots/cabin.jpg)　・　[名前と配色の定義](../Hakobune/scripts/main.gd)　・　[各行の動作名と足の位置](../Hakobune/scripts/crew_side.gd)

**ニコ**は現地で出会う仲間です。[谷の登場人物](../Hakobune/scenes/valley/valley.gd)と[ニコの姿を切り替える画面](../Hakobune/scenes/valley/expedition_hud.gd)で確認できます。[ゴーグル姿の定義](../Hakobune/scenes/valley/valley_cast.gd) と [待機](../Hakobune/scenes/crew_motion/art/goggles_idle.png) ・ [移動](../Hakobune/scenes/crew_motion/art/goggles_walk.png) ・ [各動作](../Hakobune/scenes/crew_motion/art/goggles.tres) を収録。舟内のチュー太とは別に扱っています。

## 翡翠の谷の野生生物

名前から配色とタイミング、絵から元のシートを開けます。ここでのシートは左から **南、南東、東、北東、北、北西、西、南西** の順です。

| 名前 | ゲーム内の待機シート | 動き |
|---|---|---|
| [64　ムギウサギ](../Hakobune/jade_wildlife/64/timing.json) | [![ムギウサギの8方向](../Hakobune/jade_wildlife/64/idle.png)](../Hakobune/jade_wildlife/64/idle.png) | [歩行](../Hakobune/jade_wildlife/64/walk.png) ・ [全動作](../Hakobune/jade_wildlife/64/frames.tres) |
| [65　カワマル](../Hakobune/jade_wildlife/65/timing.json) | [![カワマルの8方向](../Hakobune/jade_wildlife/65/idle.png)](../Hakobune/jade_wildlife/65/idle.png) | [歩行](../Hakobune/jade_wildlife/65/walk.png) ・ [全動作](../Hakobune/jade_wildlife/65/frames.tres) |
| [66　イワヤギ](../Hakobune/jade_wildlife/66/timing.json) | [![イワヤギの8方向](../Hakobune/jade_wildlife/66/idle.png)](../Hakobune/jade_wildlife/66/idle.png) | [歩行](../Hakobune/jade_wildlife/66/walk.png) ・ [全動作](../Hakobune/jade_wildlife/66/frames.tres) |
| [67　ヤブドリ](../Hakobune/jade_wildlife/67/timing.json) | [![ヤブドリの8方向](../Hakobune/jade_wildlife/67/idle.png)](../Hakobune/jade_wildlife/67/idle.png) | [歩行](../Hakobune/jade_wildlife/67/walk.png) ・ [全動作](../Hakobune/jade_wildlife/67/frames.tres) |
| [68　コケイノシシ](../Hakobune/jade_wildlife/68/timing.json) | [![コケイノシシの8方向](../Hakobune/moss_boar/idle.png)](../Hakobune/moss_boar/idle.png) | [歩行](../Hakobune/moss_boar/walk.png) ・ [全動作](../Hakobune/jade_wildlife/68/frames.tres) |
| [69　ホタルオ](../Hakobune/jade_wildlife/69/timing.json) | [![ホタルオの8方向](../Hakobune/jade_wildlife/69/idle.png)](../Hakobune/jade_wildlife/69/idle.png) | [歩行](../Hakobune/jade_wildlife/69/walk.png) ・ [全動作](../Hakobune/jade_wildlife/69/frames.tres) |

[谷の観察画面のコード](../Hakobune/jade_wildlife/gallery.gd)　・　[6体の素材](../Hakobune/jade_wildlife/)

68番のコケイノシシは [専用フォルダー](../Hakobune/moss_boar/) と個別の攻撃・被弾画像を使っています。[17番のモリイノシシ](Profiles/mori.md) は河原で歩く姿を試した別のデザインです。

## 以前の試作へ戻る

[ノッポクビ](Profiles/neck.md)　・　[カギヅメ](Profiles/claw.md)　・　[モリイノシシ](Profiles/mori.md)

![以前の試作](Cards/archive.jpg)
