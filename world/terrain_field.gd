class_name TerrainField
extends RefCounted
## Deterministic sculpted heightfield for Chapter 1 (Ashen Wilds).
## Produces a single ArrayMesh + matching HeightMapShape3D (<1 mm parity) with rolling hills,
## flanking valley ridges, flat story/jump pads, a carved sunken riverbed, and a twilight pond basin.

const STEP := 1.0
const X_MIN := -48.0
const X_MAX := 48.0
const Z_MIN := -200.0
const Z_MAX := 36.0
const MAP_W := 97   # (48 - -48)/1 + 1
const MAP_D := 237  # (36 - -200)/1 + 1
const CENTER := Vector3(0.0, 0.0, -82.0)
const WATER_Y := -0.25
const POND_CENTER := Vector2(12.5, -62.0)
const POND_R := 5.6

var _heights: PackedFloat32Array = PackedFloat32Array()
var _stream: Array = []
var _path: Array = []

# Flat y=0.0 pads: [center Vector2, flat_radius, blend_radius]
const FLAT_PADS := [
	[Vector2(0.0, 6.0), 5.5, 10.0],       # Start
	[Vector2(-17.0, -26.0), 7.2, 11.8],   # LEDGE_ZONE (keeps --colcheck (b) at y=0.0)
	[Vector2(-2.0, -42.0), 12.5, 18.5],   # Dragon Stone Circle
	[Vector2(-2.5, -91.6), 8.2, 13.5],    # Class Three Surge Site
	[Vector2(0.0, -152.0), 8.0, 13.5],    # Meeting Clearing
	[Vector2(-6.5, -12.0), 3.6, 6.5],     # Jump spot 2
	[Vector2(-6.5, -112.0), 3.6, 6.5],    # Jump spot 3
	[Vector2(6.5, -138.0), 3.2, 6.0],     # Jump spot 4
]

# Sculpted interior rolling hills: [center Vector2, radius, peak_height]
const HILLS := [
	[Vector2(-11.5, 4.0), 8.0, 1.35],
	[Vector2(-11.0, -10.0), 7.5, 1.2],
	[Vector2(4.2, -16.0), 5.5, 0.72],
	[Vector2(-13.5, -58.0), 9.5, 1.95],
	[Vector2(-15.5, -78.0), 9.0, 1.85],
	[Vector2(-13.0, -106.0), 9.0, 1.7],
	[Vector2(8.5, -114.0), 7.5, 1.25],
	[Vector2(-13.5, -130.0), 9.5, 1.85],
	[Vector2(-12.5, -164.0), 9.0, 1.6],
	[Vector2(9.5, -162.0), 8.0, 1.35],
]


func _init(stream_pts: Array, path_pts: Array) -> void:
	_stream = stream_pts
	_path = path_pts
	_bake()


static func _smoothstep(edge0: float, edge1: float, x: float) -> float:
	var t := clampf((x - edge0) / maxf(edge1 - edge0, 1e-5), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


static func _dist_poly(p: Vector2, pts: Array) -> float:
	var best := INF
	for i in pts.size() - 1:
		var a3: Vector3 = pts[i]
		var b3: Vector3 = pts[i + 1]
		var a := Vector2(a3.x, a3.z)
		var b := Vector2(b3.x, b3.z)
		var ab := b - a
		var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 1e-5), 0.0, 1.0)
		best = minf(best, (p - (a + ab * t)).length())
	return best


func _eval(x: float, z: float) -> float:
	var p := Vector2(x, z)
	# Base gentle organic rolling relief
	var y := 0.42 * sin(x * 0.085 + 0.6) * cos(z * 0.048 - 0.3)
	y += 0.28 * sin(x * 0.14 - z * 0.07 + 1.2)
	y += 0.18 * cos(x * 0.05 + z * 0.11)
	y += 0.22  # lift baseline slightly above 0 so valleys read cleanly

	# Interior rolling hills
	for h in HILLS:
		var c: Vector2 = h[0]
		var r: float = h[1]
		var peak: float = h[2]
		var d := p.distance_to(c)
		if d < r:
			var k := 1.0 - _smoothstep(0.0, r, d)
			y += peak * k * k

	# Flanking valley ridges along left and right sides of the playable corridor
	var ax := absf(x)
	var ridge_t := _smoothstep(16.5, 42.0, ax)
	var ridge_var := 0.72 + 0.28 * sin(z * 0.075 + (1.4 if x > 0.0 else -0.8)) + 0.16 * cos(z * 0.16 + x * 0.08)
	y += ridge_t * 6.8 * ridge_var

	# Gentle north/south end bowls outside playable bounds
	if z < -176.0:
		y += _smoothstep(-176.0, -198.0, z) * 4.5
	elif z > 15.0:
		y += _smoothstep(15.0, 34.0, z) * 3.8

	# Soften along the main trail (keep a gentle natural grade, never steep)
	var dp := _dist_poly(p, _path)
	var path_k := _smoothstep(2.2, 6.5, dp)
	var path_grade := 0.32 * sin(z * 0.055 + 0.5) + 0.18 * cos(z * 0.09)
	y = lerpf(maxf(0.0, path_grade), y, path_k)

	# Flat story / jump pads (exact y = 0.0 inside flat_radius)
	var flat_w := 1.0
	for pad in FLAT_PADS:
		var pc: Vector2 = pad[0]
		var r0: float = pad[1]
		var r1: float = pad[2]
		var d := p.distance_to(pc)
		if d < r1:
			flat_w = minf(flat_w, _smoothstep(r0, r1, d))
	y *= flat_w

	# Carve sunken riverbed along STREAM
	var ds := _dist_poly(p, _stream)
	if ds < 5.2:
		var bank_t := _smoothstep(1.5, 5.2, ds)
		var bed_y := -1.12 - 0.10 * sin(z * 0.13)
		y = lerpf(bed_y, y, bank_t)

	# Carve twilight pond basin at POND_CENTER
	var d_pond := p.distance_to(POND_CENTER)
	if d_pond < POND_R + 4.2:
		var pt := _smoothstep(POND_R - 1.4, POND_R + 4.2, d_pond)
		var pond_y := -1.20
		y = minf(y, lerpf(pond_y, y, pt))

	return y


func _bake() -> void:
	_heights.resize(MAP_W * MAP_D)
	for iz in MAP_D:
		var wz := Z_MIN + float(iz) * STEP
		var row := iz * MAP_W
		for ix in MAP_W:
			var wx := X_MIN + float(ix) * STEP
			_heights[row + ix] = _eval(wx, wz)


## Bilinear-interpolated height matching the exact quad triangulation of the mesh & HeightMapShape3D.
func height_at(wx: float, wz: float) -> float:
	var fx := clampf((wx - X_MIN) / STEP, 0.0, float(MAP_W - 1) - 1e-4)
	var fz := clampf((wz - Z_MIN) / STEP, 0.0, float(MAP_D - 1) - 1e-4)
	var ix := int(floor(fx))
	var iz := int(floor(fz))
	var tx := fx - float(ix)
	var tz := fz - float(iz)
	var h00 := _heights[iz * MAP_W + ix]
	var h10 := _heights[iz * MAP_W + ix + 1]
	var h01 := _heights[(iz + 1) * MAP_W + ix]
	var h11 := _heights[(iz + 1) * MAP_W + ix + 1]
	# Match triangle diagonal (0,0)-(1,1):
	if tx >= tz:
		return h00 + (h10 - h00) * tx + (h11 - h10) * tz
	else:
		return h00 + (h01 - h00) * tz + (h11 - h01) * tx


func normal_at(wx: float, wz: float) -> Vector3:
	var e := 0.5
	var hx := height_at(wx + e, wz) - height_at(wx - e, wz)
	var hz := height_at(wx, wz + e) - height_at(wx, wz - e)
	return Vector3(-hx, 2.0 * e, -hz).normalized()


func build_node(mat: Material) -> MeshInstance3D:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	verts.resize(MAP_W * MAP_D)
	norms.resize(MAP_W * MAP_D)
	uvs.resize(MAP_W * MAP_D)

	var half_x := float(MAP_W - 1) * 0.5 * STEP
	var half_z := float(MAP_D - 1) * 0.5 * STEP

	for iz in MAP_D:
		var lz := float(iz) * STEP - half_z
		var wz := CENTER.z + lz
		var row := iz * MAP_W
		for ix in MAP_W:
			var lx := float(ix) * STEP - half_x
			var wx := CENTER.x + lx
			var y := _heights[row + ix]
			verts[row + ix] = Vector3(lx, y, lz)
			uvs[row + ix] = Vector2(float(ix) / float(MAP_W - 1), float(iz) / float(MAP_D - 1))
			# Central difference normal from baked grid
			var xl := _heights[row + maxi(ix - 1, 0)]
			var xr := _heights[row + mini(ix + 1, MAP_W - 1)]
			var zd := _heights[maxi(iz - 1, 0) * MAP_W + ix]
			var zu := _heights[mini(iz + 1, MAP_D - 1) * MAP_W + ix]
			norms[row + ix] = Vector3(xl - xr, 2.0 * STEP, zd - zu).normalized()

	indices.resize((MAP_W - 1) * (MAP_D - 1) * 6)
	var k := 0
	for iz in MAP_D - 1:
		var r0 := iz * MAP_W
		var r1 := (iz + 1) * MAP_W
		for ix in MAP_W - 1:
			var v00 := r0 + ix
			var v10 := r0 + ix + 1
			var v01 := r1 + ix
			var v11 := r1 + ix + 1
			# Front-facing (+Y normal) CCW when viewed from above: (v00, v10, v11) & (v00, v11, v01)
			indices[k] = v00; indices[k + 1] = v10; indices[k + 2] = v11
			indices[k + 3] = v00; indices[k + 4] = v11; indices[k + 5] = v01
			k += 6

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices

	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

	var mi := MeshInstance3D.new()
	mi.name = "SculptedTerrain"
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = CENTER

	# Matching HeightMapShape3D collider (exact parity with ArrayMesh)
	var sb := StaticBody3D.new()
	sb.name = "TerrainCollision"
	sb.collision_layer = Actor.LAYER_WORLD
	sb.collision_mask = 0
	var cs := CollisionShape3D.new()
	var hms := HeightMapShape3D.new()
	hms.map_width = MAP_W
	hms.map_depth = MAP_D
	hms.map_data = _heights
	cs.shape = hms
	sb.add_child(cs)
	mi.add_child(sb)
	return mi
