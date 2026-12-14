extends Node
## SaveManager (autoload): JSON save slots.
## Web: window.localStorage through JavaScriptBridge. Desktop/editor: user://save_<slot>.json

const KEY_FMT := "awakening_of_the_flame.save.%d"


func is_web() -> bool:
	return OS.has_feature("web")


func _path(slot: int) -> String:
	return "user://save_%d.json" % slot


func save_slot(slot: int, data: Dictionary) -> bool:
	var json := JSON.stringify(data)
	if is_web():
		var js := "try{window.localStorage.setItem(%s,%s);'ok'}catch(e){'err:'+e}" % [JSON.stringify(KEY_FMT % slot), JSON.stringify(json)]
		var res: Variant = JavaScriptBridge.eval(js, true)
		if str(res) != "ok":
			push_warning("SaveManager: localStorage write failed: " + str(res))
			return false
		return true
	var f := FileAccess.open(_path(slot), FileAccess.WRITE)
	if f == null:
		push_warning("SaveManager: cannot write " + _path(slot))
		return false
	f.store_string(json)
	f.close()
	return true


func load_slot(slot: int) -> Dictionary:
	var txt := ""
	if is_web():
		var v: Variant = JavaScriptBridge.eval("window.localStorage.getItem(%s) || ''" % JSON.stringify(KEY_FMT % slot), true)
		if v != null:
			txt = str(v)
	elif FileAccess.file_exists(_path(slot)):
		txt = FileAccess.get_file_as_string(_path(slot))
	if txt == "":
		return {}
	var parsed: Variant = JSON.parse_string(txt)
	if parsed is Dictionary and int((parsed as Dictionary).get("version", 0)) >= 1:
		return parsed
	return {}


func has_save(slot: int) -> bool:
	return not load_slot(slot).is_empty()


func delete_slot(slot: int) -> void:
	if is_web():
		JavaScriptBridge.eval("window.localStorage.removeItem(%s)" % JSON.stringify(KEY_FMT % slot), true)
	elif FileAccess.file_exists(_path(slot)):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(_path(slot)))
