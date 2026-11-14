class_name FotoMeta
extends RefCounted

## Capturas con metadatos: guarda el PNG en user://fotos/ junto a un JSON ligero con la zona más cercana (según el registro del campus),
## el día y la hora del juego y el clima. La Galería del celular Lince muestra el pie de foto. Si se juega desde el editor, también copia a docs/.

const CARPETA := "user://fotos"

## Guarda `img` (+ metadatos). `pos` = posición del mundo donde se tomó; `extra` se mezcla en el JSON (p. ej. {"etiqueta": "letras"}).
## Devuelve la ruta global del PNG ("" si falló) y avisa con GameUI.foto_guardada.
static func guardar(img: Image, pos: Vector3, extra: Dictionary = {}, prefijo := "foto") -> String:
	if img == null or img.get_width() < 8:
		return ""
	var nombre := "%s_%s_%d.png" % [prefijo, Time.get_datetime_string_from_system().replace(":", "-").replace("T", "_"), Time.get_ticks_msec() % 100000]
	DirAccess.make_dir_recursive_absolute(CARPETA)
	if img.save_png("%s/%s" % [CARPETA, nombre]) != OK:
		return ""
	var meta := metadatos(pos)
	meta.merge(extra, true)
	var f := FileAccess.open("%s/%s" % [CARPETA, nombre.get_basename() + ".json"], FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(meta, "\t"))
		f.close()
	var ruta := ProjectSettings.globalize_path("%s/%s" % [CARPETA, nombre])
	if OS.has_feature("editor") and DirAccess.dir_exists_absolute(ProjectSettings.globalize_path("res://docs")):
		img.save_png(ProjectSettings.globalize_path("res://docs/" + nombre))
	if bool(meta.get("arcoiris", false)):
		var k := Horario.kardex_completar(Horario.kardex_global)
		k["fotos_arcoiris"] = int(k["fotos_arcoiris"]) + 1
		Insignias.revisar()
	GameUI.foto_guardada.emit(ruta)
	return ruta

static func metadatos(pos: Vector3) -> Dictionary:
	var h := TimeManager.hour
	return {
		"zona": RegistroCampus.zona_cercana(pos),
		"dia": Horario.DIAS[TimeManager.day_of_week] if TimeManager.day_of_week < 5 else ["Sábado", "Domingo"][clampi(TimeManager.day_of_week - 5, 0, 1)],
		"hora": "%02d:%02d" % [int(h), int((h - int(h)) * 60.0)],
		"clima": String(Clima.NOMBRES.get(Clima.estado, Clima.estado)),
		"unix": Time.get_unix_time_from_system(),
		"arcoiris": _apunta_al_arcoiris(),
	}

## ¿La cámara actual mira hacia el arcoíris posterior a la lluvia (activo y dentro de ~53° de su centro)?
static func _apunta_al_arcoiris() -> bool:
	if CicloDia.arcoiris_intensidad < 0.3:
		return false
	var arbol := Engine.get_main_loop() as SceneTree
	if arbol == null or arbol.root == null:
		return false
	var cam := arbol.root.get_viewport().get_camera_3d()
	return cam != null and (-cam.global_transform.basis.z).dot(CicloDia.arcoiris_dir) > 0.6

## Metadatos de la captura `ruta` ({} si no tiene JSON).
static func leer(ruta: String) -> Dictionary:
	var j := ProjectSettings.localize_path(ruta).get_basename() + ".json"
	if not FileAccess.file_exists(j):
		return {}
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(j))
	return d if d is Dictionary else {}

## Pie de foto: "Módulo H · Lunes 11:30 · Despejado".
static func pie(meta: Dictionary) -> String:
	if meta.is_empty():
		return ""
	return "%s · %s %s · %s%s" % [meta.get("zona", "CUCEA"), meta.get("dia", ""), meta.get("hora", ""), meta.get("clima", ""), " · 🌈 Arcoíris" if bool(meta.get("arcoiris", false)) else ""]

## La captura más reciente según sus metadatos ({} si no hay): {ruta (global), meta}.
static func ultima() -> Dictionary:
	var da := DirAccess.open(CARPETA)
	var mejor := {}
	var t_mejor := -1.0
	if da == null:
		return mejor
	for f in da.get_files():
		if f.ends_with(".png"):
			var ruta := "%s/%s" % [CARPETA, f]
			var meta := leer(ruta)
			var t := float(meta.get("unix", 0.0))
			if not meta.is_empty() and t > t_mejor:
				t_mejor = t
				mejor = {"ruta": ProjectSettings.globalize_path(ruta), "meta": meta}
	return mejor
