"""
Genera el PackedInt32Array para los TileMaps del nivel 2 (forma de L).

Formato de cada entrada en tile_data: [cell_id, source_id, atlas_coords_packed]
cell_id  = col + row * 65536   (coordenada de tile en el mapa)
source_id = siempre 1 para estas texturas (como en level_01)
atlas_coords_packed = atlas_x + atlas_y * 65536

En level_01 los atlas solo tienen la tile 0:0 y 1:0 (dos variantes horizontales)
Usamos alternancia par/impar de columna para variar entre las dos.

Arena en forma de L (en coordenadas de TILE, tile=16px):
  Zona A: col ∈ [-2, 38],  row ∈ [-13, 5]   => ancho=40, alto=18
  Zona B: col ∈ [-2, 20],  row ∈ [5,  23]   => ancho=22, alto=18

Bordes que necesitamos:
  TECHO        : row=-13, col ∈ [-2, 37]      (Brick_02 horizontal)
  PARED IZQ    : col=-2,  row ∈ [-13, 22]     (Brick_01_right vertical)
  PARED DER A  : col=38,  row ∈ [-13, 4]      (Brick_01_right vertical)
  SUELO A      : row=5,   col ∈ [20, 37]      (Brick_02_down horizontal)
  ESCALON V    : col=20,  row ∈ [5, 22]       (Brick_01_right vertical)
  SUELO B      : row=23,  col ∈ [-2, 19]      (Brick_02_down horizontal)
  SUELO INT    : row=5,   col ∈ [-2, 19]      (suelo continuo, mismo tile Brick_02_down)

TILEMAP 1 — Brick_in (Floor_01.png, source_id=1):
  Relleno interior Zona A: col ∈ [-1,37], row ∈ [-12,4]
  Relleno interior Zona B: col ∈ [-1,19], row ∈ [5,22]

TILEMAP 2 — Brick_out (Brick_01_right.png, source_id=1) — paredes verticales:
  Pared izquierda: col=-2, row ∈ [-13,22]
  Pared derecha A: col=38, row ∈ [-13,4]
  Escalón vert:   col=20, row ∈ [5,22]

TILEMAP 3 — Brick_down (Brick_02_down.png, source_id=0) — paredes horizontales:
  Techo:   row=-13, col ∈ [-2,37]
  Suelo A: row=5,   col ∈ [20,37]
  Suelo B: row=23,  col ∈ [-2,19]
"""

def cell_id(col, row):
    # Godot encode: col & 0xFFFF | (row & 0xFFFF) << 16
    # Para negativos usamos complemento a dos en 16 bits
    c = col & 0xFFFF
    r = row & 0xFFFF
    return c | (r << 16)

def atlas(ax, ay):
    return ax | (ay << 16)

def make_tilemap(cells, source_id=1, ax=0, ay=0, alternate=False):
    """cells: lista de (col, row). alternate: alterna ax entre 0 y 1 por col."""
    data = []
    for (col, row) in cells:
        cid = cell_id(col, row)
        src = source_id
        if alternate:
            atl = atlas(col % 2, 0)
        else:
            atl = atlas(ax, ay)
        data += [cid, src, atl]
    return data

# ── TILEMAP 1: Brick_in — suelo interior (Floor_01.png, source_id=1) ──────────
floor_cells = []
# Zona A interior: col -1..37, row -12..4
for row in range(-12, 5):
    for col in range(-1, 38):
        floor_cells.append((col, row))
# Zona B interior: col -1..19, row 5..22
for row in range(5, 23):
    for col in range(-1, 20):
        floor_cells.append((col, row))

brick_in = make_tilemap(floor_cells, source_id=1, ax=0, ay=0, alternate=True)

# ── TILEMAP 2: Brick_out — paredes verticales (Brick_01_right.png, source_id=1)
wall_v_cells = []
# Pared izquierda col=-2, row -13..22
for row in range(-13, 23):
    wall_v_cells.append((-2, row))
# Pared derecha Zona A col=38, row -13..4
for row in range(-13, 5):
    wall_v_cells.append((38, row))
# Escalón vertical col=20, row 5..22
for row in range(5, 23):
    wall_v_cells.append((20, row))

brick_out = make_tilemap(wall_v_cells, source_id=1, ax=0, ay=0, alternate=True)

# ── TILEMAP 3: Brick_down — paredes horizontales (Brick_02_down.png, source_id=0)
wall_h_cells = []
# Techo row=-13, col -2..37
for col in range(-2, 38):
    wall_h_cells.append((col, -13))
# Suelo A row=5, col 20..37
for col in range(20, 38):
    wall_h_cells.append((col, 5))
# Suelo B row=23, col -2..19
for col in range(-2, 20):
    wall_h_cells.append((col, 23))

brick_down = make_tilemap(wall_h_cells, source_id=0, ax=0, ay=0, alternate=True)

# ── Imprimir resultados ────────────────────────────────────────────────────────
def fmt(arr):
    return "PackedInt32Array(" + ", ".join(str(x) for x in arr) + ")"

print("=== BRICK_IN (floor) ===")
print(fmt(brick_in))
print()
print("=== BRICK_OUT (vertical walls) ===")
print(fmt(brick_out))
print()
print("=== BRICK_DOWN (horizontal walls) ===")
print(fmt(brick_down))
