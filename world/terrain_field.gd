class_name TerrainField
extends RefCounted
## Deterministic sculpted heightfield for Chapter 1 + 1,500 m x 1,500 m open-world expansion.
## Preserves the exact 1.0 m inner Chapter 1 corridor (X in [-48..48], Z in [-200..36]),
## adds a crisp 2.0 m Central Lookout Peak tile (X in [48..176], Z in [-140..-12], summit y=52 m),
## and tiles the surrounding 1,500 m x 1,500 m world (X in [-750..750], Z in [-825..675])
## into a 10x10 grid of 150 m chunks (5.0 m step) with matched HeightMapShape3D colliders.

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

# 1,500 m x 1,500 m open-world bounds (centered at (0, 0, -75))
const WORLD_X_MIN := -750.0
const WORLD_X_MAX := 750.0
const WORLD_Z_MIN := -825.0
const WORLD_Z_MAX := 675.0
const WORLD_CENTER := Vector3(0.0, 0.0, -75.0)
const OUTER_STEP := 5.0
const OUTER_W := 301  # 1500 / 5 + 1
const OUTER_D := 301  # 1500 / 5 + 1
const CHUNK_CELLS := 30  # 30 * 5m = 150m per chunk -> 10x10 chunks
const CHUNK_GRID := 10

# Central Lookout Peak (52 m tall climbable summit with 1.5-turn spiral trail)
const LOOKOUT_CENTER := Vector2(110.0, -75.0)
const LOOKOUT_PEAK_Y := 52.0
const LOOKOUT_TOP_R := 11.5
const LOOKOUT_BASE_R := 60.0
const LOOKOUT_TRAIL_START_ANG := 2.65  # West-South approach from Chapter 1 valley
const LOOKOUT_TRAIL_TURNS := 1.5
const LOOKOUT_STEP := 2.0
const LOOKOUT_X_MIN := 48.0
const LOOKOUT_X_MAX := 176.0
const LOOKOUT_Z_MIN := -140.0
const LOOKOUT_Z_MAX := -12.0
const LOOKOUT_W := 65  # 128 / 2 + 1
const LOOKOUT_D := 65  # 128 / 2 + 1

# Outer twilight lake basins
const EAST_LAKE_CENTER := Vector2(260.0, -290.0)
const EAST_LAKE_R := 92.0
const WEST_LAKE_CENTER := Vector2(-290.0, 120.0)
const WEST_LAKE_R := 72.0

var _heights: PackedFloat32Array = PackedFloat32Array()
var _lookout_heights: PackedFloat32Array = PackedFloat32Array()
var _outer_heights: PackedFloat32Array = PackedFloat32Array()
var _stream: Array = []
var _path: Array = []
var _city_gallery: bool = false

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


func _init(stream_pts: Array, path_pts: Array, city_gallery: bool = false) -> void:
	_stream = stream_pts
	_path = path_pts
	_city_gallery = city_gallery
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


## Returns world (x, y, z) along the Central Lookout spiral trail for u in [0.0..1.0].
func lookout_trail_point(u: float) -> Vector3:
	var uc := clampf(u, 0.0, 1.0)
	var ang := LOOKOUT_TRAIL_START_ANG + uc * LOOKOUT_TRAIL_TURNS * TAU
	var r := lerpf(56.0, LOOKOUT_TOP_R + 0.5, uc)
	var wx := LOOKOUT_CENTER.x + cos(ang) * r
	var wz := LOOKOUT_CENTER.y + sin(ang) * r
	return Vector3(wx, height_at(wx, wz), wz)


func _eval_city_inner(x: float, z: float) -> float:
	# Ancient Gearhollow terraced test district:
	# - South Gate Plaza & Lower Working Quarter (z >= -46): flat y = 0.0
	# - Central Avenue Ramp (z in [-56..-46], |x| < 9.5): smooth 0.0 -> +1.40 m
	# - Flanking Retaining Wall Embankment (|x| >= 9.5): crisp rise at z = -51
	# - Upper Citadel & Monument Terrace (z in [-86..-56]): flat y = +1.40 m
	# - Northern Wilds & Ancient Groves (z < -86): gentle rolling rise to +2.6 m
	var ax := absf(x)
	var y := 0.0
	if z < -46.0:
		var ramp_k := 1.0 - _smoothstep(7.5, 11.5, ax)
		var ramp_t := _smoothstep(-46.0, -56.0, z)
		var wall_t := _smoothstep(-49.0, -53.0, z)
		var rise_t := lerpf(wall_t, ramp_t, ramp_k)
		y = 1.40 * rise_t
	if z < -86.0:
		var wild_t := _smoothstep(-86.0, -118.0, z)
		var undul := 0.28 * sin(x * 0.11 + 0.4) * cos(z * 0.09) + 0.16 * sin(x * 0.21 - z * 0.14)
		y += wild_t * (1.15 + undul)
	# Gentle twilight valley slopes framing the city perimeter (outside |x| > 29 or z > 16 or z < -126)
	var edge_x := _smoothstep(29.0, 46.0, ax)
	var edge_s := _smoothstep(16.0, 34.0, z)
	var edge_n := _smoothstep(-126.0, -152.0, z)
	var rim := maxf(edge_x, maxf(edge_s, edge_n))
	if rim > 0.0:
		var rim_var := 0.78 + 0.22 * sin(z * 0.08 + x * 0.05)
		y += rim * rim * 6.2 * rim_var
	return y


func _eval_inner(x: float, z: float) -> float:
	if _city_gallery:
		return _eval_city_inner(x, z)
	var p := Vector2(x, z)
	# Base gentle organic rolling relief
	var y := 0.42 * sin(x * 0.085 + 0.6) * cos(z * 0.048 - 0.3)
	y += 0.28 * sin(x * 0.14 - z * 0.07 + 1.2)
	y += 0.18 * cos(x * 0.05 + z * 0.11)
	y += 0.22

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

	# Soften along the main trail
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


func _eval_outer(x: float, z: float) -> float:
	var p := Vector2(x, z)
	# Broad multi-octave rolling open-world valleys & ridges (kept < 24 deg slope everywhere)
	var y := 6.0
	y += 9.5 * sin(x * 0.0085 + 0.4) * cos(z * 0.0078 - 0.3)
	y += 6.2 * sin(x * 0.017 - z * 0.013 + 1.1)
	y += 3.4 * cos(x * 0.031 + z * 0.027 - 0.7)
	y += 1.4 * sin(x * 0.058 - z * 0.049 + 2.0)

	# Broad gentle foothill rise toward the 1,500 m world perimeter
	var edge_d := maxf(absf(x), absf(z - WORLD_CENTER.z))
	var rim_t := _smoothstep(540.0, 745.0, edge_d)
	var rim_var := 0.75 + 0.25 * sin(atan2(z - WORLD_CENTER.z, x) * 7.0 + 0.8)
	y += rim_t * rim_t * 26.0 * rim_var

	# Keep outer terrain above water except inside carved lake basins
	y = maxf(y, 1.4)

	# Carve North-East Twilight Lake basin
	var d_el := p.distance_to(EAST_LAKE_CENTER)
	var el_mod := EAST_LAKE_R + 14.0 * sin(atan2(z - EAST_LAKE_CENTER.y, x - EAST_LAKE_CENTER.x) * 3.0 + 0.5)
	if d_el < el_mod + 52.0:
		var lt := _smoothstep(el_mod - 18.0, el_mod + 52.0, d_el)
		y = lerpf(-2.1, y, lt)

	# Carve South-West Twilight Lake basin
	var d_wl := p.distance_to(WEST_LAKE_CENTER)
	var wl_mod := WEST_LAKE_R + 11.0 * cos(atan2(z - WEST_LAKE_CENTER.y, x - WEST_LAKE_CENTER.x) * 4.0 - 0.4)
	if d_wl < wl_mod + 45.0:
		var wt := _smoothstep(wl_mod - 15.0, wl_mod + 45.0, d_wl)
		y = lerpf(-1.85, y, wt)

	# Central Lookout Peak (52 m tall) with smooth 1.5-turn walkable spiral trail
	var rel := p - LOOKOUT_CENTER
	var d_lk := rel.length()
	if d_lk < LOOKOUT_BASE_R + 16.0:
		# Level a gentle base apron around the lookout foot so the trailhead joins cleanly
		var apron_t := _smoothstep(LOOKOUT_BASE_R - 2.0, LOOKOUT_BASE_R + 16.0, d_lk)
		var base_h := lerpf(5.5, y, apron_t)
		var peak_t := 1.0 - _smoothstep(LOOKOUT_TOP_R, LOOKOUT_BASE_R, d_lk)
		# Natural rocky cone profile with subtle ridge ribs
		var ang := atan2(rel.y, rel.x)
		var rib := 1.0 + 0.045 * sin(ang * 5.0 + 0.4) * (1.0 - peak_t) * peak_t * 4.0
		var cone_y := lerpf(base_h, LOOKOUT_PEAK_Y, peak_t * peak_t * (3.0 - 2.0 * peak_t) * 0.55 + peak_t * 0.45) * rib
		if d_lk <= LOOKOUT_TOP_R:
			cone_y = LOOKOUT_PEAK_Y

		# Carve smooth 1.5-turn spiral trail (~9.4 deg grade)
		var da := fposmod(ang - LOOKOUT_TRAIL_START_ANG, TAU)
		var total_ang := LOOKOUT_TRAIL_TURNS * TAU
		var best_dr := INF
		var best_u := 0.0
		for turn_k in 2:
			var theta := da + float(turn_k) * TAU
			if theta >= -0.18 and theta <= total_ang + 0.18:
				var u := clampf(theta / total_ang, 0.0, 1.0)
				var rc := lerpf(56.0, LOOKOUT_TOP_R + 0.5, u)
				var dr := absf(d_lk - rc)
				if dr < best_dr:
					best_dr = dr
					best_u = u
		if best_dr < 5.8:
			var trail_y := lerpf(base_h, LOOKOUT_PEAK_Y, best_u)
			var tw := 1.0 - _smoothstep(3.0, 5.8, best_dr)
			cone_y = lerpf(cone_y, trail_y, tw)
		y = cone_y

	return y


func _eval(x: float, z: float) -> float:
	# 100% exact Chapter 1 inner corridor inside X in [-26..26], Z in [-180..18]
	var wx_in := 1.0 - _smoothstep(26.0, 46.0, absf(x))
	var wz_lo := _smoothstep(-198.0, -180.0, z)
	var wz_hi := 1.0 - _smoothstep(18.0, 34.0, z)
	var inner_w := wx_in * wz_lo * wz_hi
	if inner_w >= 0.9999:
		return _eval_inner(x, z)
	if inner_w <= 0.0001:
		return _eval_outer(x, z)
	return lerpf(_eval_outer(x, z), _eval_inner(x, z), inner_w)


func _bake() -> void:
	# 1. Inner 1.0 m corridor grid
	_heights.resize(MAP_W * MAP_D)
	for iz in MAP_D:
		var wz := Z_MIN + float(iz) * STEP
		var row := iz * MAP_W
		for ix in MAP_W:
			var wx := X_MIN + float(ix) * STEP
			_heights[row + ix] = _eval(wx, wz)

	# 2. Central Lookout 2.0 m grid
	_lookout_heights.resize(LOOKOUT_W * LOOKOUT_D)
	for iz in LOOKOUT_D:
		var wz := LOOKOUT_Z_MIN + float(iz) * LOOKOUT_STEP
		var row := iz * LOOKOUT_W
		for ix in LOOKOUT_W:
			var wx := LOOKOUT_X_MIN + float(ix) * LOOKOUT_STEP
			_lookout_heights[row + ix] = _eval(wx, wz)

	# 3. Outer 1,500 m x 1,500 m (5.0 m grid)
	_outer_heights.resize(OUTER_W * OUTER_D)
	for iz in OUTER_D:
		var wz := WORLD_Z_MIN + float(iz) * OUTER_STEP
		var row := iz * OUTER_W
		for ix in OUTER_W:
			var wx := WORLD_X_MIN + float(ix) * OUTER_STEP
			_outer_heights[row + ix] = _eval(wx, wz)


static func _sample_grid(grid: PackedFloat32Array, w: int, d: int, x0: float, z0: float, step: float, wx: float, wz: float) -> float:
	var fx := clampf((wx - x0) / step, 0.0, float(w - 1) - 1e-4)
	var fz := clampf((wz - z0) / step, 0.0, float(d - 1) - 1e-4)
	var ix := int(floor(fx))
	var iz := int(floor(fz))
	var tx := fx - float(ix)
	var tz := fz - float(iz)
	var h00 := grid[iz * w + ix]
	var h10 := grid[iz * w + ix + 1]
	var h01 := grid[(iz + 1) * w + ix]
	var h11 := grid[(iz + 1) * w + ix + 1]
	if tx >= tz:
		return h00 + (h10 - h00) * tx + (h11 - h10) * tz
	else:
		return h00 + (h01 - h00) * tz + (h11 - h01) * tx


## Bilinear-interpolated height matching the exact quad triangulation of the active mesh & HeightMapShape3D.
func height_at(wx: float, wz: float) -> float:
	if wx >= X_MIN and wx <= X_MAX and wz >= Z_MIN and wz <= Z_MAX:
		return _sample_grid(_heights, MAP_W, MAP_D, X_MIN, Z_MIN, STEP, wx, wz)
	if wx >= LOOKOUT_X_MIN and wx <= LOOKOUT_X_MAX and wz >= LOOKOUT_Z_MIN and wz <= LOOKOUT_Z_MAX:
		return _sample_grid(_lookout_heights, LOOKOUT_W, LOOKOUT_D, LOOKOUT_X_MIN, LOOKOUT_Z_MIN, LOOKOUT_STEP, wx, wz)
	return _sample_grid(_outer_heights, OUTER_W, OUTER_D, WORLD_X_MIN, WORLD_Z_MIN, OUTER_STEP, wx, wz)


func normal_at(wx: float, wz: float) -> Vector3:
	var e := 0.5
	var hx := height_at(wx + e, wz) - height_at(wx - e, wz)
	var hz := height_at(wx, wz + e) - height_at(wx, wz - e)
	return Vector3(-hx, 2.0 * e, -hz).normalized()


static func _build_tile(tile_name: String, grid: PackedFloat32Array, w: int, d: int, step: float, center: Vector3, mat: Material) -> MeshInstance3D:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	verts.resize(w * d)
	norms.resize(w * d)
	uvs.resize(w * d)

	var half_x := float(w - 1) * 0.5 * step
	var half_z := float(d - 1) * 0.5 * step

	for iz in d:
		var lz := float(iz) * step - half_z
		var row := iz * w
		for ix in w:
			var lx := float(ix) * step - half_x
			var y := grid[row + ix]
			verts[row + ix] = Vector3(lx, y, lz)
			uvs[row + ix] = Vector2(float(ix) / float(w - 1), float(iz) / float(d - 1))
			var xl := grid[row + maxi(ix - 1, 0)]
			var xr := grid[row + mini(ix + 1, w - 1)]
			var zd := grid[maxi(iz - 1, 0) * w + ix]
			var zu := grid[mini(iz + 1, d - 1) * w + ix]
			norms[row + ix] = Vector3(xl - xr, 2.0 * step, zd - zu).normalized()

	indices.resize((w - 1) * (d - 1) * 6)
	var k := 0
	for iz in d - 1:
		var r0 := iz * w
		var r1 := (iz + 1) * w
		for ix in w - 1:
			var v00 := r0 + ix
			var v10 := r0 + ix + 1
			var v01 := r1 + ix
			var v11 := r1 + ix + 1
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
	mi.name = tile_name
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = center

	var sb := StaticBody3D.new()
	sb.name = tile_name + "Collision"
	sb.collision_layer = Actor.LAYER_WORLD
	sb.collision_mask = 0
	var cs := CollisionShape3D.new()
	var hms := HeightMapShape3D.new()
	hms.map_width = w
	hms.map_depth = d
	hms.map_data = grid
	cs.shape = hms
	cs.scale = Vector3(step, 1.0, step)
	sb.add_child(cs)
	mi.add_child(sb)
	return mi


func build_node(mat: Material) -> MeshInstance3D:
	return _build_tile("SculptedTerrain", _heights, MAP_W, MAP_D, STEP, CENTER, mat)


func build_lookout_node(mat: Material) -> MeshInstance3D:
	var lcenter := Vector3((LOOKOUT_X_MIN + LOOKOUT_X_MAX) * 0.5, 0.0, (LOOKOUT_Z_MIN + LOOKOUT_Z_MAX) * 0.5)
	return _build_tile("LookoutPeakTerrain", _lookout_heights, LOOKOUT_W, LOOKOUT_D, LOOKOUT_STEP, lcenter, mat)


static func _inside_hires(wx: float, wz: float, margin: float = 0.0) -> bool:
	if wx > X_MIN + margin and wx < X_MAX - margin and wz > Z_MIN + margin and wz < Z_MAX - margin:
		return true
	if wx > LOOKOUT_X_MIN + margin and wx < LOOKOUT_X_MAX - margin and wz > LOOKOUT_Z_MIN + margin and wz < LOOKOUT_Z_MAX - margin:
		return true
	return false


## Builds one outer 150 m x 150 m chunk (cx, cz in 0..CHUNK_GRID-1) with matching HeightMapShape3D.
## Quads strictly inside the high-res inner/lookout tiles are omitted to avoid z-fighting.
func build_outer_chunk(cx: int, cz: int, mat: Material) -> MeshInstance3D:
	var cw := CHUNK_CELLS + 1
	var cd := CHUNK_CELLS + 1
	var gx0 := cx * CHUNK_CELLS
	var gz0 := cz * CHUNK_CELLS
	var x0 := WORLD_X_MIN + float(gx0) * OUTER_STEP
	var z0 := WORLD_Z_MIN + float(gz0) * OUTER_STEP
	var half := float(CHUNK_CELLS) * 0.5 * OUTER_STEP
	var chunk_center := Vector3(x0 + half, 0.0, z0 + half)

	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var col_heights := PackedFloat32Array()
	verts.resize(cw * cd)
	norms.resize(cw * cd)
	uvs.resize(cw * cd)
	col_heights.resize(cw * cd)

	for iz in cd:
		var gz := gz0 + iz
		var wz := WORLD_Z_MIN + float(gz) * OUTER_STEP
		var lz := float(iz) * OUTER_STEP - half
		var lrow := iz * cw
		for ix in cw:
			var gx := gx0 + ix
			var wx := WORLD_X_MIN + float(gx) * OUTER_STEP
			var lx := float(ix) * OUTER_STEP - half
			var y := _outer_heights[gz * OUTER_W + gx]
			# Slightly sink overlapping collider/mesh verts strictly inside high-res footprints
			var inside := _inside_hires(wx, wz, 2.5)
			verts[lrow + ix] = Vector3(lx, y - (0.04 if inside else 0.0), lz)
			col_heights[lrow + ix] = y - (0.85 if inside else 0.0)
			uvs[lrow + ix] = Vector2(float(gx) / float(OUTER_W - 1), float(gz) / float(OUTER_D - 1))
			var xl := _outer_heights[gz * OUTER_W + maxi(gx - 1, 0)]
			var xr := _outer_heights[gz * OUTER_W + mini(gx + 1, OUTER_W - 1)]
			var zd := _outer_heights[maxi(gz - 1, 0) * OUTER_W + gx]
			var zu := _outer_heights[mini(gz + 1, OUTER_D - 1) * OUTER_W + gx]
			norms[lrow + ix] = Vector3(xl - xr, 2.0 * OUTER_STEP, zd - zu).normalized()

	var indices := PackedInt32Array()
	for iz in CHUNK_CELLS:
		var wz_mid := z0 + (float(iz) + 0.5) * OUTER_STEP
		var r0 := iz * cw
		var r1 := (iz + 1) * cw
		for ix in CHUNK_CELLS:
			var wx_mid := x0 + (float(ix) + 0.5) * OUTER_STEP
			# Skip quads whose center is well inside the high-res 1 m or 2 m tiles
			if _inside_hires(wx_mid, wz_mid, 2.6):
				continue
			var v00 := r0 + ix
			var v10 := r0 + ix + 1
			var v01 := r1 + ix
			var v11 := r1 + ix + 1
			indices.append(v00); indices.append(v10); indices.append(v11)
			indices.append(v00); indices.append(v11); indices.append(v01)

	if indices.is_empty():
		return null

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices

	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

	var mi := MeshInstance3D.new()
	mi.name = "OuterTerrain_%d_%d" % [cx, cz]
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = chunk_center
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var sb := StaticBody3D.new()
	sb.name = mi.name + "Col"
	sb.collision_layer = Actor.LAYER_WORLD
	sb.collision_mask = 0
	var cs := CollisionShape3D.new()
	var hms := HeightMapShape3D.new()
	hms.map_width = cw
	hms.map_depth = cd
	hms.map_data = col_heights
	cs.shape = hms
	cs.scale = Vector3(OUTER_STEP, 1.0, OUTER_STEP)
	sb.add_child(cs)
	mi.add_child(sb)
	return mi
