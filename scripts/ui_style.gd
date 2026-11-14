class_name UiStyle
extends RefCounted

## Estilos de UI compartidos por menú principal, pausa, opciones y selector de ranuras (todo se construye por código).

static func panel() -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.05, 0.06, 0.09, 0.92)
	s.border_color = Color(1, 1, 1, 0.18)
	s.set_border_width_all(1)
	s.set_corner_radius_all(10)
	s.set_content_margin_all(20)
	return s

static func label(text: String, size := 20, color := Color.WHITE) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l

static func button(text: String, ancho := 260.0) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(ancho, 46)
	b.add_theme_font_size_override("font_size", 20)
	return b

## ScrollContainer con barra discreta (delgada, redondeada, semitransparente) y sin desplazamiento horizontal. Rueda del mouse y
## trackpad funcionan por defecto; con `tecla_desplazar` también las flechas, Re Pág y Av Pág.
static func scroll(alto: float, ancho := 0.0) -> ScrollContainer:
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(ancho, alto)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	var barra := sc.get_v_scroll_bar()
	var riel := StyleBoxFlat.new()
	riel.bg_color = Color(1, 1, 1, 0.05)
	riel.set_corner_radius_all(4)
	riel.content_margin_left = 4.0
	riel.content_margin_right = 4.0
	barra.add_theme_stylebox_override("scroll", riel)
	for nombre in ["grabber", "grabber_highlight", "grabber_pressed"]:
		var g := StyleBoxFlat.new()
		g.bg_color = Color(0.55, 0.85, 1.0, 0.35 if nombre == "grabber" else 0.65)
		g.set_corner_radius_all(4)
		g.content_margin_left = 4.0
		g.content_margin_right = 4.0
		barra.add_theme_stylebox_override(nombre, g)
	return sc

## Flechas arriba/abajo y Re Pág/Av Pág desplazan el ScrollContainer. Devuelve true si consumió la tecla.
static func tecla_desplazar(sc: ScrollContainer, event: InputEvent) -> bool:
	if sc == null or not sc.is_visible_in_tree() or not (event is InputEventKey) or not event.pressed:
		return false
	var k := event as InputEventKey
	var paso := 36
	match k.physical_keycode:
		KEY_UP:
			sc.scroll_vertical -= paso
		KEY_DOWN:
			sc.scroll_vertical += paso
		KEY_PAGEUP:
			sc.scroll_vertical -= int(sc.size.y * 0.8)
		KEY_PAGEDOWN:
			sc.scroll_vertical += int(sc.size.y * 0.8)
		KEY_HOME:
			sc.scroll_vertical = 0
		KEY_END:
			sc.scroll_vertical = 100000
		_:
			return false
	return true

## Alto de la pantalla (en unidades de la interfaz) para que los paneles ajusten su contenido a 1280×720.
static func alto_pantalla(nodo: Node) -> float:
	if alto_forzado > 0.0:
		return alto_forzado
	return nodo.get_viewport().get_visible_rect().size.y

## Pruebas: fija un alto de pantalla (p. ej. 648 = 1280×720 con el escalado de la interfaz); 0 = el real.
static var alto_forzado := 0.0
