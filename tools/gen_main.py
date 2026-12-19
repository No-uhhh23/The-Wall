# OUT OF DATE: this generated the first version of scenes/main.tscn. The
# outpost now lives in scenes/outpost/outpost.tscn (built by
# scripts/outpost/outpost_builder.gd) and main.tscn is edited directly.
# Running this would overwrite main.tscn with the old small outpost.
import math, sys

out_path = sys.argv[1]

def basis(rx=0.0, ry=0.0, rz=0.0):
    # Godot default euler order YXZ: B = Ry * Rx * Rz
    def mm(a, b):
        return [[sum(a[i][k] * b[k][j] for k in range(3)) for j in range(3)] for i in range(3)]
    cx, sx = math.cos(math.radians(rx)), math.sin(math.radians(rx))
    cy, sy = math.cos(math.radians(ry)), math.sin(math.radians(ry))
    cz, sz = math.cos(math.radians(rz)), math.sin(math.radians(rz))
    Rx = [[1, 0, 0], [0, cx, -sx], [0, sx, cx]]
    Ry = [[cy, 0, sy], [0, 1, 0], [-sy, 0, cy]]
    Rz = [[cz, -sz, 0], [sz, cz, 0], [0, 0, 1]]
    return mm(mm(Ry, Rx), Rz)

def tf(pos, rx=0.0, ry=0.0, rz=0.0, b=None):
    m = b or basis(rx, ry, rz)
    # Transform3D lists basis columns (x axis, y axis, z axis), then origin
    cols = [m[r][c] for c in range(3) for r in range(3)]
    vals = cols + list(pos)
    return "Transform3D(%s)" % ", ".join(("%.5g" % v) for v in vals)

def v3(v):
    return "Vector3(%s)" % ", ".join("%.5g" % x for x in v)

subs = []
nodes = []

def mat(id_, color, rough=0.9, emission=None):
    s = '[sub_resource type="StandardMaterial3D" id="%s"]\nalbedo_color = Color(%s, 1)\nroughness = %s\n' % (id_, ", ".join("%.3g" % c for c in color), rough)
    if emission:
        s += "emission_enabled = true\nemission = Color(%s, 1)\nemission_energy_multiplier = 2.0\n" % ", ".join("%.3g" % c for c in emission)
    subs.append(s)

def node(name, type_, parent=".", **props):
    head = '[node name="%s" type="%s" parent="%s"' % (name, type_, parent)
    if "groups" in props:
        head += ' groups=[%s]' % ", ".join('"%s"' % g for g in props.pop("groups"))
    head += "]"
    lines = [head] + ["%s = %s" % (k, v) for k, v in props.items()]
    nodes.append("\n".join(lines) + "\n")

mat("Mat_rock", (0.42, 0.38, 0.34))
mat("Mat_rock_dark", (0.3, 0.27, 0.25))
mat("Mat_ground", (0.36, 0.42, 0.25))
mat("Mat_cliff", (0.38, 0.33, 0.28))
mat("Mat_wood", (0.45, 0.3, 0.18))
mat("Mat_valley", (0.25, 0.35, 0.3))
mat("Mat_ring", (0.55, 0.2, 0.15), rough=0.7)
mat("Mat_portal", (0.05, 0.02, 0.1), emission=(0.35, 0.2, 0.9))
roof_colors = [(0.6, 0.15, 0.12), (0.15, 0.35, 0.55), (0.45, 0.2, 0.5), (0.7, 0.55, 0.2)]
for i, c in enumerate(roof_colors):
    mat("Mat_roof%d" % i, c, rough=0.95)

subs.append('''[sub_resource type="ProceduralSkyMaterial" id="Sky_mat"]
sky_top_color = Color(0.32, 0.45, 0.68, 1)
sky_horizon_color = Color(0.72, 0.68, 0.62, 1)
ground_bottom_color = Color(0.2, 0.22, 0.2, 1)
ground_horizon_color = Color(0.72, 0.68, 0.62, 1)
''')
subs.append('''[sub_resource type="Sky" id="Sky_res"]
sky_material = SubResource("Sky_mat")
''')
subs.append('''[sub_resource type="Environment" id="Env"]
background_mode = 2
sky = SubResource("Sky_res")
tonemap_mode = 2
ambient_light_source = 3
ssao_enabled = true
fog_enabled = true
fog_light_color = Color(0.68, 0.66, 0.64, 1)
fog_density = 0.0012
fog_sky_affect = 0.3
''')
subs.append('''[sub_resource type="BoxShape3D" id="Shape_safe"]
size = Vector3(200, 60, 110)
''')
subs.append('''[sub_resource type="BoxShape3D" id="Shape_shaft"]
size = Vector3(10, 10, 20)
''')
subs.append('''[sub_resource type="PlaneMesh" id="Mesh_valley"]
size = Vector2(6000, 6000)
''')
subs.append('''[sub_resource type="QuadMesh" id="Mesh_portal"]
size = Vector2(10, 15)
''')

# ---------------- root & environment ----------------
nodes.append('[node name="Main" type="Node3D"]\nscript = ExtResource("1_main")\n')
node("WorldEnvironment", "WorldEnvironment", environment='SubResource("Env")')
node("Sun", "DirectionalLight3D", transform=tf((0, 50, 0), rx=-45, ry=30), light_energy="1.2", shadow_enabled="true", directional_shadow_max_distance="300.0")

# ---------------- terrain ----------------
node("Terrain", "Node3D")
node("OutpostGround", "CSGBox3D", "Terrain", transform=tf((0, -150, -15)), use_collision="true", size=v3((200, 300, 110)), material='SubResource("Mat_ground")')
# cliff face skirt slightly proud of the ground edge so the drop reads as rock
node("CliffFace", "CSGBox3D", "Terrain", transform=tf((0, -151, 40.5)), size=v3((200, 298, 1)), material='SubResource("Mat_cliff")')
nodes.append('[node name="ValleyFloor" type="MeshInstance3D" parent="Terrain"]\ntransform = %s\nmesh = SubResource("Mesh_valley")\nsurface_material_override/0 = SubResource("Mat_valley")\n' % tf((0, -420, 1500)))
for side in (-1, 1):
    node("Ridge%s" % ("West" if side < 0 else "East"), "CSGBox3D", "Terrain",
         transform=tf((side * 112, 30, -12), rz=side * 6), use_collision="true",
         size=v3((30, 90, 115)), material='SubResource("Mat_rock")')
for side in (-1, 1):
    node("Railing%s" % ("West" if side < 0 else "East"), "CSGBox3D", "Terrain",
         transform=tf((side * 54, 0.9, 38.5)), use_collision="true",
         size=v3((88, 0.3, 0.3)), material='SubResource("Mat_wood")')
for x in range(-96, 97, 8):
    if abs(x) < 10:
        continue
    node("Post%d" % (x + 100), "CSGBox3D", "Terrain", transform=tf((x, 0.5, 38.5)),
         use_collision="true", size=v3((0.3, 1.0, 0.3)), material='SubResource("Mat_wood")')

# ---------------- the wall ----------------
node("Wall", "CSGCombiner3D", transform=tf((0, 0, 0)), use_collision="true")
node("MainRock", "CSGBox3D", "Wall", transform=tf((0, 88, -95)), size=v3((440, 180, 70)), material='SubResource("Mat_rock")')
crags = [  # x, y, z, sx, sy, sz, rx, ry, rz
    (-45, 55, -63, 22, 120, 14, 4, 8, 5), (-82, 40, -62, 30, 90, 12, -3, -6, -4),
    (38, 60, -63, 18, 130, 14, 5, -10, -3), (74, 35, -61, 26, 80, 12, -2, 12, 6),
    (-20, 150, -62, 60, 40, 16, 10, 0, 8), (25, 165, -64, 70, 40, 18, -8, 5, -6),
    (-120, 120, -66, 50, 120, 20, 0, 15, 3), (120, 110, -66, 50, 120, 20, 0, -15, -3),
    (0, 190, -80, 120, 40, 40, 12, 0, 0),
]
for i, (x, y, z, sx, sy, sz, rx, ry, rz) in enumerate(crags):
    node("Crag%d" % i, "CSGBox3D", "Wall", transform=tf((x, y, z), rx, ry, rz),
         size=v3((sx, sy, sz)), material='SubResource("%s")' % ("Mat_rock_dark" if i % 2 else "Mat_rock"))
# Shaft carved through: a box plus a round arch on top.
node("ShaftCut", "CSGBox3D", "Wall", transform=tf((0, 5, -75)), operation="2", size=v3((10, 10, 40)))
node("ShaftArch", "CSGCylinder3D", "Wall", transform=tf((0, 10, -75), rx=90), operation="2", radius="5.0", height="40.0", sides="24")

nodes.append('[node name="ShaftGlow" type="MeshInstance3D" parent="."]\ntransform = %s\nmesh = SubResource("Mesh_portal")\nsurface_material_override/0 = SubResource("Mat_portal")\n' % tf((0, 7.5, -94.5)))
node("ShaftLight", "OmniLight3D", transform=tf((0, 6, -88)), light_color="Color(0.5, 0.35, 1, 1)", light_energy="3.0", omni_range="20.0")
for side in (-1, 1):
    tag = "West" if side < 0 else "East"
    node("TorchPost" + tag, "CSGBox3D", transform=tf((side * 7.5, 1.5, -57)), use_collision="true", size=v3((0.5, 3, 0.5)), material='SubResource("Mat_wood")')
    node("Torch" + tag, "OmniLight3D", transform=tf((side * 7.5, 3.4, -57)), light_color="Color(1, 0.6, 0.25, 1)", light_energy="2.5", omni_range="14.0", shadow_enabled="true")

nodes.append('[node name="FirstShaft" type="Area3D" parent="." groups=["shafts"]]\ntransform = %s\nscript = ExtResource("3_shaft")\nshaft_name = "The First Shaft"\n' % tf((0, 5, -80)))
node("CollisionShape3D", "CollisionShape3D", "FirstShaft", shape='SubResource("Shape_shaft")')
nodes.append('[node name="ShaftSign" type="Label3D" parent="."]\ntransform = %s\nbillboard = 1\nfont_size = 120\noutline_size = 24\nmodulate = Color(1, 0.85, 0.6, 1)\ntext = "THE FIRST SHAFT"\n' % tf((0, 13.5, -58)))

# ---------------- outpost ----------------
node("Outpost", "Node3D")
stalls = [("Armory", -30, -30), ("Loot Exchange", 30, -30), ("Relic Dealer", -30, 5), ("Cartographer", 30, 5)]
for i, (label, x, z) in enumerate(stalls):
    n = label.replace(" ", "")
    face = 1 if x < 0 else -1   # counters face the central plaza
    node(n, "Node3D", "Outpost", transform=tf((x, 0, z), ry=90 * face))
    node("Hut", "CSGBox3D", "Outpost/" + n, transform=tf((0, 1.6, -1)), use_collision="true", size=v3((7, 3.2, 4)), material='SubResource("Mat_wood")')
    node("Counter", "CSGBox3D", "Outpost/" + n, transform=tf((0, 0.55, 1.8)), use_collision="true", size=v3((7, 1.1, 0.8)), material='SubResource("Mat_wood")')
    node("Roof", "CSGBox3D", "Outpost/" + n, transform=tf((0, 3.5, 0.2), rx=-10), use_collision="true", size=v3((8.5, 0.3, 7)), material='SubResource("Mat_roof%d")' % i)
    nodes.append('[node name="Sign" type="Label3D" parent="Outpost/%s"]\ntransform = %s\nbillboard = 1\nfont_size = 72\noutline_size = 16\ntext = "%s"\n' % (n, tf((0, 5, 0)), label.upper()))

node("DuelRing", "CSGCylinder3D", "Outpost", transform=tf((0, 0.02, -8)), radius="9.0", height="0.04", sides="48", material='SubResource("Mat_ring")')
nodes.append('[node name="DuelSign" type="Label3D" parent="Outpost"]\ntransform = %s\nbillboard = 1\nfont_size = 72\noutline_size = 16\nmodulate = Color(1, 0.6, 0.5, 1)\ntext = "DUEL RING"\n' % tf((0, 3, -8)))

nodes.append('[node name="SafeZone" type="Area3D" parent="."]\ntransform = %s\nscript = ExtResource("2_safe")\n' % tf((0, 20, -15)))
node("CollisionShape3D", "CollisionShape3D", "SafeZone", shape='SubResource("Shape_safe")')

# ---------------- actors ----------------
node("PlayerSpawn", "Marker3D", transform=tf((0, 1, 33)))
nodes.append('[node name="Player" parent="." instance=ExtResource("4_player")]\ntransform = %s\n' % tf((0, 1, 33)))
node("NPCs", "Node3D")

# ---------------- HUD ----------------
node("HUD", "CanvasLayer")
node("ZoneLabel", "Label", "HUD", offset_left="20.0", offset_top="16.0", offset_right="420.0", offset_bottom="50.0", theme_override_font_sizes_font_size="26", text='"OUTPOST - SAFE ZONE"')
node("MessageLabel", "Label", "HUD", anchors_preset="10", anchor_right="1.0", offset_top="160.0", offset_bottom="260.0", grow_horizontal="2", theme_override_font_sizes_font_size="30", horizontal_alignment="1")
node("HelpLabel", "Label", "HUD", anchors_preset="2", anchor_top="1.0", anchor_bottom="1.0", offset_left="20.0", offset_top="-50.0", offset_right="700.0", offset_bottom="-16.0", grow_vertical="0", modulate="Color(1, 1, 1, 0.7)", text='"WASD move   Shift run   Space jump   Mouse look   Esc free mouse"')

nodes = [n for n in nodes if n]
# theme override keys use slashes in tscn
nodes = [n.replace("theme_override_font_sizes_font_size", "theme_override_font_sizes/font_size") for n in nodes]

ext = '''[ext_resource type="Script" path="res://scripts/main.gd" id="1_main"]
[ext_resource type="Script" path="res://scripts/world/safe_zone.gd" id="2_safe"]
[ext_resource type="Script" path="res://scripts/world/shaft_entrance.gd" id="3_shaft"]
[ext_resource type="PackedScene" path="res://scenes/characters/player.tscn" id="4_player"]
'''
with open(out_path, "w", encoding="utf-8", newline="\n") as f:
    f.write('[gd_scene load_steps=%d format=3]\n\n' % (len(subs) + 5))
    f.write(ext + "\n")
    f.write("\n".join(subs) + "\n")
    f.write("\n".join(nodes))
print("wrote", out_path, len(nodes), "nodes")
