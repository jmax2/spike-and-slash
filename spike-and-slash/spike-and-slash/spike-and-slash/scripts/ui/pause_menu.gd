class_name PauseMenu
extends CanvasLayer
## Menu di pausa (Esc o P): Riprendi, Ricomincia, Regole, apri cartella dei log, Esci.
## Usa Control veri (Button), quindi funziona con frecce + INVIO e anche col mouse.

const RULES := """[font_size=26][color=#ffd966][b]OBIETTIVO[/b][/color][/font_size]
Sei uno schiacciatore: la palla e' la tua arma. Completa il girone di 3 partite a ondate e sconfiggi il boss "Il Muro Invalicabile". Perdi se i tuoi HP arrivano a 0.

[font_size=26][color=#ffd966][b]COMANDI[/b][/color][/font_size]
[b]A / D[/b] o frecce: muoviti      [b]W / Spazio / freccia su[/b]: salta (premilo ancora in aria: doppio salto)
[b]J / X[/b]: colpisci. A terra alza la palla, in aria la schiaccia
[b]K / C[/b]: richiama la palla vicino a te (ha un tempo di ricarica)
[b]S / freccia giu'[/b]: scendi attraverso una piattaforma su cui stai
[b]L / Maiusc[/b]: scatto veloce. Poi resti lento e non puoi colpire per un attimo
[b]Esc / P[/b]: pausa e regole      [b]R[/b]: ricomincia (a fine partita)      [b]F1[/b]: info di debug
Nei menu: frecce (o A/D) per scegliere, [b]INVIO[/b] o Spazio per confermare, oppure tasti 1-2-3 o clic del mouse.

[font_size=26][color=#ffd966][b]LA PALLA[/b][/color][/font_size]
La palla ferma resta li' (cerchio che pulsa). Colpiscila a terra per alzarla, poi saltaci incontro e schiacciala. La palla rimbalza sui bordi dell'arena e fa danno ai nemici che tocca.
[b]Rally[/b]: ogni colpo in aria prima che tocchi terra aumenta il danno (+25% a colpo). Se tocca il pavimento il rally riparte da zero. Pareti e soffitto non lo azzerano.
[b]Rimbalzi[/b]: dopo il colpo, ogni rimbalzo riduce il danno. Colpiscila di nuovo in aria per tornare a farne tanto.

[font_size=26][color=#ffd966][b]PIATTAFORME[/b][/color][/font_size]
Due piattaforme: si attraversano saltando da sotto e sono solide da sopra. La bassa si raggiunge col doppio salto, l'alta solo salendo dalla bassa. La palla ci rimbalza sopra (il rally continua, il danno cala come per ogni rimbalzo); se si ferma su una piattaforma il rally finisce. Da su puoi schiacciare la palla verso il basso, ma i nemici sono a terra: non restare fermo troppo a lungo.

[font_size=26][color=#ffd966][b]PARTITE, PUNTI E POTENZIAMENTI[/b][/color][/font_size]
Ogni partita ha piu' ondate. Tra una partita e l'altra recuperi un po' di HP e scegli un potenziamento (perk). Prima di iniziare scegli il ruolo: ognuno ha pregi e difetti, e quelli bloccati si sbloccano completando gironi.
Ogni kill vale 100 punti x il moltiplicatore del rally. A fine partita: bonus partita e bonus per gli HP rimasti. Classifica finale: BRONZO, ARGENTO, ORO.

[font_size=26][color=#ffd966][b]NEMICI[/b][/color][/font_size]
[b]Runner[/b]: corrono verso di te e fanno danno al contatto.
[b]Boss[/b]: si copre con lo scudo (danni ridotti), carica e, sotto meta' vita, lancia palle a parabola. E' stordito dopo la carica: quello e' il momento per colpirlo.

[font_size=26][color=#ffd966][b]CONSIGLI[/b][/color][/font_size]
Non rincorrere la palla a ogni costo: se tocca terra usa K per richiamarla. Lo scatto serve a raggiungere la palla che cade o a evitare un nemico, ma ti lascia scoperto. Dopo un danno hai un secondo di invulnerabilita'."""

var closed_frame := -10   # frame in cui il menu si e' chiuso (l'HUD ignora gli input di quel frame)

var _open := false
var _was_paused := false
var _root := Control.new()
var _menu := CenterContainer.new()
var _rules := CenterContainer.new()
var _first_button: Button
var _back_button: Button
var _rules_text := RichTextLabel.new()


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	var theme := Theme.new()
	theme.default_font_size = 22
	for state in ["normal", "hover", "pressed", "focus"]:
		var box := StyleBoxFlat.new()
		box.bg_color = Color(0.16, 0.17, 0.25)
		box.set_border_width_all(2)
		box.border_color = Color(0.35, 0.38, 0.55)
		box.set_corner_radius_all(6)
		box.content_margin_left = 18.0
		box.content_margin_right = 18.0
		box.content_margin_top = 8.0
		box.content_margin_bottom = 8.0
		if state == "hover" or state == "focus":
			box.bg_color = Color(0.24, 0.26, 0.4)
			box.border_color = Color(1.0, 0.85, 0.4)
		theme.set_stylebox(state, "Button", box)
	_root.theme = theme
	add_child(_root)

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.78)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(dim)

	_build_menu()
	_build_rules()
	_show_menu()


func is_open() -> bool:
	return _open


func _build_menu() -> void:
	_menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(_menu)
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(420.0, 0.0)
	box.add_theme_constant_override("separation", 12)
	_menu.add_child(box)

	var title := Label.new()
	title.text = "PAUSA"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 48)
	title.add_theme_color_override("font_color", Color(1.0, 0.85, 0.4))
	box.add_child(title)

	_first_button = _button(box, "Riprendi", close)
	_button(box, "Ricomincia", _on_restart)
	_button(box, "Regole e comandi", _show_rules)
	_button(box, "Apri cartella dei log", _on_open_folder)
	_button(box, "Esci dal gioco", _on_quit)

	var hint := Label.new()
	hint.text = "Frecce per scegliere, INVIO per confermare, Esc per riprendere"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 15)
	hint.add_theme_color_override("font_color", Color(0.7, 0.75, 0.9))
	box.add_child(hint)

	var path := Label.new()
	path.text = "Salvataggi e log (playtest.csv):\n%s" % ProjectSettings.globalize_path("user://")
	path.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	path.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	path.add_theme_font_size_override("font_size", 13)
	path.add_theme_color_override("font_color", Color(0.55, 0.6, 0.75))
	box.add_child(path)


func _build_rules() -> void:
	_rules.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(_rules)
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.1, 0.11, 0.17)
	style.border_color = Color(0.4, 0.43, 0.55)
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	style.set_content_margin_all(24.0)
	panel.add_theme_stylebox_override("panel", style)
	panel.custom_minimum_size = Vector2(1120.0, 640.0)
	_rules.add_child(panel)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	panel.add_child(col)

	_rules_text.bbcode_enabled = true
	_rules_text.text = RULES
	_rules_text.scroll_active = true
	_rules_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_rules_text.add_theme_font_size_override("normal_font_size", 17)
	_rules_text.add_theme_font_size_override("bold_font_size", 17)
	col.add_child(_rules_text)

	var scroll_hint := Label.new()
	scroll_hint.text = "Frecce su/giu' o rotella per scorrere   -   Esc o INVIO per tornare indietro"
	scroll_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	scroll_hint.add_theme_font_size_override("font_size", 14)
	scroll_hint.add_theme_color_override("font_color", Color(0.7, 0.75, 0.9))
	col.add_child(scroll_hint)

	_back_button = _button(col, "Indietro", _show_menu)
	_back_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER


func _button(parent: Control, text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_ALL
	b.pressed.connect(action)
	parent.add_child(b)
	return b


func _show_menu() -> void:
	_menu.visible = true
	_rules.visible = false
	if _open:
		_first_button.grab_focus.call_deferred()


func _show_rules() -> void:
	_menu.visible = false
	_rules.visible = true
	_rules_text.scroll_to_line(0)
	_back_button.grab_focus.call_deferred()


func open() -> void:
	if _open:
		return
	_open = true
	_was_paused = get_tree().paused
	get_tree().paused = true
	visible = true
	_show_menu()


func close() -> void:
	if not _open:
		return
	_open = false
	visible = false
	closed_frame = Engine.get_process_frames()
	get_tree().paused = _was_paused


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") and not event.is_echo():
		get_viewport().set_input_as_handled()
		if not _open:
			open()
		elif _rules.visible:
			_show_menu()
		else:
			close()


func _process(delta: float) -> void:
	# Nelle regole le frecce su/giu' scorrono il testo.
	if _open and _rules.visible:
		var bar := _rules_text.get_v_scroll_bar()
		bar.value += Input.get_axis("ui_up", "ui_down") * 700.0 * delta


func _on_restart() -> void:
	_open = false
	get_tree().paused = false
	get_tree().reload_current_scene()


func _on_open_folder() -> void:
	OS.shell_open(ProjectSettings.globalize_path("user://"))


func _on_quit() -> void:
	get_tree().quit()
