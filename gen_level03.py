import os

# ============================================================
# Genera level_03.tscn identico en estructura al nivel 2
# pero con forma de CRUZ
#
# Diseno de la cruz (en tiles de 16px):
#   Brazo horizontal: col [-2, 37], row [-8, 7]  = 40 ancho x 16 alto
#   Brazo vertical:   col [14, 23], row [-22, 21] = 10 ancho x 44 alto
#
# Las paredes (Brick_out/Brick_down) son de 2 tiles de grosor
# igual que el nivel 2.
#
# Colisiones: solo los bordes EXTERNOS de la cruz, con
# hueco exacto donde los brazos se cruzan.
# ============================================================

def enc(col, row):
    return ((row & 0xFFFF) << 16) | (col & 0xFFFF)

# Dimensiones
H_col = range(-2, 38)   # 40 tiles
H_row = range(-8, 8)    # 16 tiles
V_col = range(14, 24)   # 10 tiles
V_row = range(-22, 22)  # 44 tiles

def in_cross(col, row):
    return ((col in H_col) and (row in H_row)) or \
           ((col in V_col) and (row in V_row))

# ---- EXTERIOR (relleno de fondo con Brick_02_down, source 0) ----
ext = []
for row in range(-28, 30):
    for col in range(-10, 50):
        ext += [enc(col, row), 0, (col + row) % 2]

# ---- INTERIOR piso (Floor_01, source 1) ----
interior = []
for row in range(-22, 22):
    for col in range(-2, 38):
        if in_cross(col, row):
            interior += [enc(col, row), 1, (col + row) % 2]

# ---- PAREDES VERTICALES Brick_out (Brick_01_right, source 1) ----
# col=-3 y col=38 para toda la altura del brazo H
# col=13 y col=24 para las extensiones V fuera del H
out_v = []
for row in H_row:
    out_v += [enc(-3, row), 1, 0]
    out_v += [enc(38, row), 1, 0]
for row in V_row:
    if row not in H_row:
        out_v += [enc(13, row), 1, 0]
        out_v += [enc(24, row), 1, 0]

# ---- PAREDES HORIZONTALES Brick_down (Brick_02_down, source 0) ----
# row=-9 y row=8 para todo el ancho del brazo H
# row=-23 y row=22 para todo el ancho del brazo V
down_h = []
for col in H_col:
    down_h += [enc(col, -9), 0, col % 2]
    down_h += [enc(col, 8),  0, col % 2]
for col in V_col:
    down_h += [enc(col, -23), 0, col % 2]
    down_h += [enc(col, 22),  0, col % 2]

def arr(lst):
    return "PackedInt32Array(" + ", ".join(str(x) for x in lst) + ")"

# ============================================================
# Colisiones exactas de la cruz:
#
# Brazo H (pixels): X=[-32,608], Y=[-128,112]  (col*16, row*16)
#   Top H:    row=-9  -> Y=-144, width=40*16+2*16=672, centerX=((-2+37)/2)*16=280 -> 280
#   Bot H:    row= 8  -> Y= 128... espera: row=8 es la fila de pared, center=128+8=136
#   Left H:   col=-3  -> X=-48, height=16*16=256, centerY=0
#   Right H:  col=38  -> X=608, height=256, centerY=0
#
# Recalculo exacto:
#   El interior H va de row -8 a row 7 inclusive = 16 tiles
#   Pared top esta en row -9: centro Y = -9*16 + 8 = -144+8 = -136... 
#   En Godot el origen del tile es su esquina sup-izq.
#   Centro del tile (row=-9) = row*16 + 8 = -144+8 = -136
#   Pero la colision cubre el tile completo, center = -136, height=16
#
#   Sin embargo para ser consistente con nivel 2 uso centro de masa:
#   Top H: centro Y = -144 (esquina sup del tile -9 = -9*16=-144, +8=centro=-136)
#          Usare -136 para ser preciso
#   Bot H: row=8, centro = 8*16+8 = 136
#   Left H: col=-3, centro = -3*16+8 = -40, height del brazo H = 16*16=256
#   Right H: col=38, centro = 38*16+8 = 616, height=256
#
#   Top V: row=-23, centro = -23*16+8 = -360, width=V_col=10*16=160+2*16=192 (con paredes)
#           centerX = (14*16+8 + 23*16+8)/2 = (224+8+368+8)/2 = 304
#   Bot V: row=22, centro = 22*16+8 = 360
#   Left V upper: col=13, X=13*16+8=216, row -22 a -9 (excl H) = 13 tiles
#                 center Y = (-22*16+8 + -9*16+8)/2 ... tiles -22 to -10 = 13 tiles
#                 top of range: row=-22 -> Y=-352, bot: row=-10 -> Y=-160
#                 center = (-352+8 + -160+8)/2 = (-344 + -152)/2 = -248
#                 height = 13*16 = 208
#   Right V upper: col=24, X=24*16+8=392
#   Left V lower:  col=13, row 8 to 21 = 14 tiles
#                  top: row=8->Y=128, bot: row=21->Y=336
#                  center = (128+8 + 336+8)/2 = (136+344)/2 = 240
#                  height = 14*16 = 224  ... hmm, brazo V va hasta row 21 inclusive
#                  rows 8..21 = 14 tiles pero la pared bot del H esta en row=8
#                  Entonces el pasillo libre es rows 8 a 21 en col 14-23
#                  La pared lateral col=13 va de row 8 a row 21 = 14 tiles = 224px
#                  center Y = (8*16+8 + 21*16+8)/2 = (136+344)/2 = 240
#   Right V lower: col=24, same

# Dimensiones colisiones (en pixels):
#   Top/Bot H: width = 40 tiles * 16 = 640px (solo el interior, sin las paredes laterales)
#              Mas preciso: desde col -2 hasta col 37 = 40 tiles
#              Godot RectangleShape size = full width of wall tile row
#              = (38 - (-3) + 1) * 16 / ajuste... 
#              Usare el mismo enfoque que nivel 2: tamano aproximado que cubra bien

# Simplifico: uso medidas redondeadas claras
# Cruz H: 40 cols * 16 = 640px interior + 2 paredes de 16 = 672 total
# Cruz H height: 16 rows * 16 = 256px
# Cruz V: 10 cols * 16 = 160px interior + 2 paredes de 16 = 192 total  
# Extensiones V: (22-8) = 14 rows * 16 = 224px cada extension

TILE = 16

# Posiciones de paredes (centro del RectangleShape2D)
# Top H wall: row -9, cols -3..37 (42 tiles = 672px), center col = (-3+37)/2 = 17 -> X=17*16+8=280
topH_cx = ((-3 + 37) * TILE + TILE) // 2  # 280
topH_cy = -9 * TILE + TILE // 2            # -136
topH_w  = 42 * TILE                        # 672
topH_h  = TILE                             # 16

# Bot H wall: row 8
botH_cx = topH_cx                          # 280
botH_cy = 8 * TILE + TILE // 2            # 136
botH_w  = topH_w
botH_h  = TILE

# Left H wall: col -3, rows -9..8 (18 tiles = 288px)
leftH_cx = -3 * TILE + TILE // 2          # -40
leftH_cy = ((-9 + 8) * TILE + TILE) // 2  # -8  (promedio filas -9..8)
leftH_w  = TILE                            # 16
leftH_h  = 18 * TILE                      # 288

# Right H wall: col 38
rightH_cx = 38 * TILE + TILE // 2         # 616
rightH_cy = leftH_cy
rightH_w  = TILE
rightH_h  = leftH_h

# Top V wall: row -23, cols 13..24 (12 tiles = 192px)
topV_cx = (13 * TILE + TILE // 2 + 24 * TILE + TILE // 2) // 2  # 304
topV_cy = -23 * TILE + TILE // 2                                  # -360
topV_w  = 12 * TILE                                               # 192
topV_h  = TILE

# Bot V wall: row 22
botV_cx = topV_cx
botV_cy = 22 * TILE + TILE // 2                                   # 360
botV_w  = topV_w
botV_h  = TILE

# Left V upper: col 13, rows -22..-9 exclusive of H (rows -22..-10 = 13 tiles)
leftVup_cx = 13 * TILE + TILE // 2                                # 216
leftVup_cy = ((-22 + (-10)) * TILE + TILE) // 2                  # -256
leftVup_w  = TILE
leftVup_h  = 13 * TILE                                            # 208

# Right V upper: col 24
rightVup_cx = 24 * TILE + TILE // 2                               # 392
rightVup_cy = leftVup_cy
rightVup_w  = TILE
rightVup_h  = leftVup_h

# Left V lower: col 13, rows 8..21 (14 tiles)
leftVdn_cx = leftVup_cx
leftVdn_cy = ((8 + 21) * TILE + TILE) // 2                        # 240
leftVdn_w  = TILE
leftVdn_h  = 14 * TILE                                             # 224

# Right V lower: col 24
rightVdn_cx = rightVup_cx
rightVdn_cy = leftVdn_cy
rightVdn_w  = TILE
rightVdn_h  = leftVdn_h

scene = f"""[gd_scene format=3 uid="uid://level_03_scene"]

[ext_resource type="Script" path="res://Scenes/scripts/level_03.gd" id="1_lvl3"]
[ext_resource type="PackedScene" uid="uid://bhar7mgqdsufr" path="res://Scenes/player.tscn" id="2_player"]
[ext_resource type="PackedScene" uid="uid://ehi8lntgugts" path="res://Scenes/enemy.tscn" id="3_enemy"]
[ext_resource type="PackedScene" uid="uid://dji5hhw1i4p2b" path="res://Scenes/enemy_02.tscn" id="4_enemy02"]
[ext_resource type="Texture2D" uid="uid://u0grsnr6p88s" path="res://Floor/Floor_01.png" id="5_floor"]
[ext_resource type="Texture2D" uid="uid://b2o5aq1i6fijn" path="res://Scenary/Brick_01_right.png" id="6_brickside"]
[ext_resource type="Texture2D" uid="uid://xil0cwi2gf71" path="res://Scenary/Brick_02_down.png" id="7_brickdown"]

[sub_resource type="TileSetAtlasSource" id="AtlasFloor"]
texture = ExtResource("5_floor")
0:0/0 = 0
1:0/0 = 0
0:1/0 = 0
1:1/0 = 0

[sub_resource type="TileSet" id="TileSet_floor"]
tile_size = Vector2i(16, 16)
sources/1 = SubResource("AtlasFloor")

[sub_resource type="TileSetAtlasSource" id="AtlasSide"]
texture = ExtResource("6_brickside")
0:0/0 = 0
1:0/0 = 0
0:1/0 = 0
1:1/0 = 0

[sub_resource type="TileSet" id="TileSet_side"]
tile_size = Vector2i(16, 16)
sources/1 = SubResource("AtlasSide")

[sub_resource type="TileSetAtlasSource" id="AtlasDown"]
texture = ExtResource("7_brickdown")
0:0/0 = 0
1:0/0 = 0
0:1/0 = 0
1:1/0 = 0

[sub_resource type="TileSet" id="TileSet_down"]
tile_size = Vector2i(16, 16)
sources/0 = SubResource("AtlasDown")

[sub_resource type="TileSet" id="TileSet_exterior"]
tile_size = Vector2i(16, 16)
sources/0 = SubResource("AtlasDown")

[sub_resource type="RectangleShape2D" id="W_TopH"]
size = Vector2({topH_w}, {topH_h})

[sub_resource type="RectangleShape2D" id="W_BotH"]
size = Vector2({botH_w}, {botH_h})

[sub_resource type="RectangleShape2D" id="W_LeftH"]
size = Vector2({leftH_w}, {leftH_h})

[sub_resource type="RectangleShape2D" id="W_RightH"]
size = Vector2({rightH_w}, {rightH_h})

[sub_resource type="RectangleShape2D" id="W_TopV"]
size = Vector2({topV_w}, {topV_h})

[sub_resource type="RectangleShape2D" id="W_BotV"]
size = Vector2({botV_w}, {botV_h})

[sub_resource type="RectangleShape2D" id="W_LVup"]
size = Vector2({leftVup_w}, {leftVup_h})

[sub_resource type="RectangleShape2D" id="W_RVup"]
size = Vector2({rightVup_w}, {rightVup_h})

[sub_resource type="RectangleShape2D" id="W_LVdn"]
size = Vector2({leftVdn_w}, {leftVdn_h})

[sub_resource type="RectangleShape2D" id="W_RVdn"]
size = Vector2({rightVdn_w}, {rightVdn_h})

[node name="Level03" type="Node2D"]
script = ExtResource("1_lvl3")

[node name="Background" type="CanvasLayer" parent="."]
layer = -1

[node name="BGRect" type="ColorRect" parent="Background"]
anchors_preset = 15
anchor_right = 1.0
anchor_bottom = 1.0
grow_horizontal = 2
grow_vertical = 2
mouse_filter = 2
color = Color(0, 0, 0, 1)

[node name="Brick_exterior" type="TileMap" parent="."]
tile_set = SubResource("TileSet_exterior")
format = 2
layer_0/tile_data = {arr(ext)}

[node name="Brick_in" type="TileMap" parent="."]
tile_set = SubResource("TileSet_floor")
format = 2
layer_0/tile_data = {arr(interior)}

[node name="Brick_out" type="TileMap" parent="."]
tile_set = SubResource("TileSet_side")
format = 2
layer_0/tile_data = {arr(out_v)}

[node name="Brick_down" type="TileMap" parent="."]
tile_set = SubResource("TileSet_down")
format = 2
layer_0/tile_data = {arr(down_h)}

[node name="Walls" type="StaticBody2D" parent="."]

[node name="TopH" type="CollisionShape2D" parent="Walls"]
position = Vector2({topH_cx}, {topH_cy})
shape = SubResource("W_TopH")

[node name="BotH" type="CollisionShape2D" parent="Walls"]
position = Vector2({botH_cx}, {botH_cy})
shape = SubResource("W_BotH")

[node name="LeftH" type="CollisionShape2D" parent="Walls"]
position = Vector2({leftH_cx}, {leftH_cy})
shape = SubResource("W_LeftH")

[node name="RightH" type="CollisionShape2D" parent="Walls"]
position = Vector2({rightH_cx}, {rightH_cy})
shape = SubResource("W_RightH")

[node name="TopV" type="CollisionShape2D" parent="Walls"]
position = Vector2({topV_cx}, {topV_cy})
shape = SubResource("W_TopV")

[node name="BotV" type="CollisionShape2D" parent="Walls"]
position = Vector2({botV_cx}, {botV_cy})
shape = SubResource("W_BotV")

[node name="LeftV_up" type="CollisionShape2D" parent="Walls"]
position = Vector2({leftVup_cx}, {leftVup_cy})
shape = SubResource("W_LVup")

[node name="RightV_up" type="CollisionShape2D" parent="Walls"]
position = Vector2({rightVup_cx}, {rightVup_cy})
shape = SubResource("W_RVup")

[node name="LeftV_dn" type="CollisionShape2D" parent="Walls"]
position = Vector2({leftVdn_cx}, {leftVdn_cy})
shape = SubResource("W_LVdn")

[node name="RightV_dn" type="CollisionShape2D" parent="Walls"]
position = Vector2({rightVdn_cx}, {rightVdn_cy})
shape = SubResource("W_RVdn")

[node name="player" parent="." instance=ExtResource("2_player")]
position = Vector2(100, 0)

[node name="Enemy_01" parent="." instance=ExtResource("3_enemy")]
position = Vector2(200, -50)

[node name="Enemy_02" parent="." instance=ExtResource("3_enemy")]
position = Vector2(380, -60)

[node name="Enemy_03" parent="." instance=ExtResource("3_enemy")]
position = Vector2(500, 20)

[node name="Enemy_04" parent="." instance=ExtResource("3_enemy")]
position = Vector2(300, 50)

[node name="Enemy_05" parent="." instance=ExtResource("4_enemy02")]
position = Vector2(150, -80)

[node name="Enemy_06" parent="." instance=ExtResource("4_enemy02")]
position = Vector2(450, -70)

[node name="Enemy_07" parent="." instance=ExtResource("4_enemy02")]
position = Vector2(260, -30)

[node name="Enemy_08" parent="." instance=ExtResource("3_enemy")]
position = Vector2(300, -180)

[node name="Enemy_09" parent="." instance=ExtResource("3_enemy")]
position = Vector2(300, 180)

[node name="Enemy_10" parent="." instance=ExtResource("4_enemy02")]
position = Vector2(300, -270)

[node name="Enemy_11" parent="." instance=ExtResource("4_enemy02")]
position = Vector2(300, 270)

[node name="Enemy_12" parent="." instance=ExtResource("3_enemy")]
position = Vector2(260, -220)

[node name="Enemy_13" parent="." instance=ExtResource("3_enemy")]
position = Vector2(340, 220)

[node name="Enemy_14" parent="." instance=ExtResource("4_enemy02")]
position = Vector2(50, -50)

[node name="Enemy_15" parent="." instance=ExtResource("4_enemy02")]
position = Vector2(560, 30)

[node name="LevelHUD" type="CanvasLayer" parent="."]
layer = 10

[node name="TransitionFlash" type="ColorRect" parent="LevelHUD"]
anchors_preset = 15
anchor_right = 1.0
anchor_bottom = 1.0
grow_horizontal = 2
grow_vertical = 2
mouse_filter = 2
color = Color(0.1, 0.96, 1, 0.45)

[node name="BannerLabel" type="Label" parent="LevelHUD"]
anchors_preset = 8
anchor_left = 0.5
anchor_top = 0.5
anchor_right = 0.5
anchor_bottom = 0.5
offset_left = -180.0
offset_top = -44.0
offset_right = 180.0
offset_bottom = 20.0
grow_horizontal = 2
grow_vertical = 2
theme_override_colors/font_color = Color(0.1, 0.96, 1, 1)
theme_override_colors/font_outline_color = Color(0, 0, 0, 1)
theme_override_constants/outline_size = 8
theme_override_font_sizes/font_size = 42
text = "LEVEL 3"
horizontal_alignment = 1
vertical_alignment = 1
"""

out = os.path.join("Scenes", "level_03.tscn")
with open(out, "w", encoding="utf-8") as f:
    f.write(scene)
print(f"OK: {os.path.getsize(out)} bytes")
print(f"EXT:{len(ext)//3} IN:{len(interior)//3} OUT:{len(out_v)//3} DOWN:{len(down_h)//3}")
print(f"TopH center=({topH_cx},{topH_cy}) size=({topH_w},{topH_h})")
print(f"LeftH center=({leftH_cx},{leftH_cy}) size=({leftH_w},{leftH_h})")
print(f"LeftVup center=({leftVup_cx},{leftVup_cy}) size=({leftVup_w},{leftVup_h})")
print(f"LeftVdn center=({leftVdn_cx},{leftVdn_cy}) size=({leftVdn_w},{leftVdn_h})")
