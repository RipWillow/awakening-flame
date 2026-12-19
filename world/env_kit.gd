extends RefCounted
## Environment kit: turns glTF props (Quaternius CC0 nature pack) into chunked MultiMeshes
## with shared shader materials, so a whole forest is a handful of draw calls per chunk.

const BARK_TRI := preload("res://shaders/bark_tri.gdshader")
const FOLIAGE := preload("res://shaders/foliage.gdshader")
const ROCK_TRI := preload("res://shaders/rock_tri.gdshader")
const BUSH_BEND := preload("res://shaders/bush_bend.gdshader")
const T_BARK := preload("res://assets/terrain/bark_alb.jpg")
const T_GRASS := preload("res://assets/terrain/grass_alb.jpg")
const T_FOREST := preload("res://assets/terrain/forest_alb.jpg")
const T_ROCK := preload("res://assets/terrain/rock_alb.jpg")

static var _parts: Dictionary = {}
static var _mats: Dictionary = {}


static func m(key: String) -> Material:
	if _mats.has(key):
		return _mats[key]
	var sm := ShaderMaterial.new()
	match key:
		"bark", "bark_dim":
			sm.shader = BARK_TRI
			sm.set_shader_parameter("bark_alb", T_BARK)
			if key == "bark_dim":
				sm.set_shader_parameter("vein_strength", 0.6)
		"leaf", "leaf_dark", "leaf_low", "grass":
			sm.shader = FOLIAGE
			sm.set_shader_parameter("detail", T_GRASS)
			if key == "leaf_dark":
				sm.set_shader_parameter("base_color", Color(0.12, 0.24, 0.23))
				sm.set_shader_parameter("tip_color", Color(0.28, 0.46, 0.42))
			elif key == "leaf_low":
				sm.set_shader_parameter("height_ref", 1.2)
				sm.set_shader_parameter("sway", 0.05)
				sm.set_shader_parameter("base_color", Color(0.18, 0.32, 0.24))
				sm.set_shader_parameter("tip_color", Color(0.42, 0.6, 0.45))
				sm.set_shader_parameter("normal_up", 0.5)
			elif key == "grass":
				sm.set_shader_parameter("height_ref", 1.1)
				sm.set_shader_parameter("sway", 0.12)
				sm.set_shader_parameter("base_color", Color(0.2, 0.32, 0.19))
				sm.set_shader_parameter("tip_color", Color(0.5, 0.68, 0.45))
				sm.set_shader_parameter("normal_up", 0.85)
				sm.set_shader_parameter("height_ref", 0.8)
				sm.set_shader_parameter("shimmer", 0.25)
				sm.set_shader_parameter("detail_tile", 1.5)
		"rock", "moss":
			sm.shader = ROCK_TRI
			sm.set_shader_parameter("rock_alb", T_ROCK)
			sm.set_shader_parameter("moss_alb", T_FOREST if key == "rock" else T_GRASS)
			if key == "moss":
				sm.set_shader_parameter("moss_bias", 1.0)
		"glow_cyan":
			var s := StandardMaterial3D.new()
			s.albedo_color = Color(0.3, 0.85, 0.9)
			s.emission_enabled = true
			s.emission = Color(0.2, 0.9, 1.0)
			s.emission_energy_multiplier = 1.6
			_mats[key] = s
			return s
		"glow_amber":
			var s2 := StandardMaterial3D.new()
			s2.albedo_color = Color(0.95, 0.7, 0.3)
			s2.emission_enabled = true
			s2.emission = Color(1.0, 0.6, 0.2)
			s2.emission_energy_multiplier = 0.9
			_mats[key] = s2
			return s2
		_:
			push_warning("EnvKit: unknown material " + key)
	_mats[key] = sm
	return sm


## Default glTF-material-name -> kit material mapping for the nature pack.
const DEFAULT_MAP := {
	"Wood": "bark", "Green": "leaf", "DarkGreen": "leaf_dark", "Leaves": "leaf",
	"Rock": "rock", "Cyan": "glow_cyan", "Yellow": "glow_amber", "Pink": "glow_cyan",
	"Mushroom_Top": "glow_cyan", "Mushroom_Bottom": "glow_amber",
}


## Mesh parts of a glb with materials remapped. Returns [{mesh, xf, aabb}], cached per path+map.
static func parts(path: String, remap: Dictionary = {}, bend_height: float = 0.0) -> Array:
	var key := path + str(remap) + "#" + str(bend_height)
	if _parts.has(key):
		return _parts[key]
	var out: Array = []
	var ps := load(path) as PackedScene
	if ps == null:
		push_warning("EnvKit: missing " + path)
		return out
	var root := ps.instantiate() as Node3D
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		var t := Transform3D()
		var c: Node = mi
		while c != root and c != null:
			if c is Node3D:
				t = (c as Node3D).transform * t
			c = c.get_parent()
		var mesh := mi.mesh.duplicate() as ArrayMesh
		for s in mesh.get_surface_count():
			var src := mesh.surface_get_material(s)
			var nm := src.resource_name if src != null else ""
			var k: String = remap.get(nm, DEFAULT_MAP.get(nm, ""))
			if k != "":
				mesh.surface_set_material(s, m(k))
			elif bend_height > 0.0 and src is BaseMaterial3D:
				var bm := src as BaseMaterial3D
				if bm.albedo_texture != null:
					var bsm := ShaderMaterial.new()
					bsm.shader = BUSH_BEND
					bsm.set_shader_parameter("albedo_tex", bm.albedo_texture)
					bsm.set_shader_parameter("tint", bm.albedo_color)
					bsm.set_shader_parameter("height_ref", bend_height)
					mesh.surface_set_material(s, bsm)
		out.append({"mesh": mesh, "xf": t, "aabb": t * mi.get_aabb()})
	root.free()
	_parts[key] = out
	return out


static func bounds(path: String) -> AABB:
	var ps := parts(path)
	if ps.is_empty():
		return AABB(Vector3.ZERO, Vector3.ONE)
	var b: AABB = ps[0]["aabb"]
	for p in ps:
		b = b.merge(p["aabb"])
	return b


## Instance one glb many times as chunked MultiMeshInstance3D nodes under parent.
static func scatter(parent: Node, path: String, xforms: Array, remap: Dictionary = {}, chunk: float = 32.0, vis_end: float = 0.0, shadows: bool = true, group: String = "", bend_height: float = 0.0) -> Array:
	var made: Array = []
	if xforms.is_empty():
		return made
	var buckets: Dictionary = {}
	for xf in xforms:
		var o: Vector3 = (xf as Transform3D).origin
		var k := Vector2i(floori(o.x / chunk), floori(o.z / chunk))
		if not buckets.has(k):
			buckets[k] = []
		buckets[k].append(xf)
	for part in parts(path, remap, bend_height):
		for k in buckets:
			var list: Array = buckets[k]
			var center := Vector3((k.x + 0.5) * chunk, 0.0, (k.y + 0.5) * chunk)
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = part["mesh"]
			mm.instance_count = list.size()
			for i in list.size():
				mm.set_instance_transform(i, (list[i] as Transform3D).translated(-center) * (part["xf"] as Transform3D))
			var mmi := MultiMeshInstance3D.new()
			mmi.multimesh = mm
			var wl: Array = []
			for i in list.size():
				wl.append((list[i] as Transform3D) * (part["xf"] as Transform3D))
			mmi.set_meta("xforms", wl)  # world-space instance transforms (headless can't read MultiMesh back)
			mmi.position = center
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if vis_end > 0.0:
				mmi.visibility_range_end = vis_end
				mmi.visibility_range_end_margin = 4.0
			if group != "":
				mmi.add_to_group(group)
			parent.add_child(mmi)
			made.append(mmi)
	return made
