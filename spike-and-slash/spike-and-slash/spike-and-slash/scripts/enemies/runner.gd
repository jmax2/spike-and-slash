class_name Runner
extends Dummy
## Primo nemico: corre verso il giocatore e gli fa danno al contatto.
## Muore a 0 HP (non rinasce). Il danno al giocatore ha cooldown tramite i frame di invulnerabilità.

const SPEED := 110.0
const CONTACT_DAMAGE := 15.0

var player: Player
var speed_mult := 1.0


func _init() -> void:
	body_size = Vector2(40.0, 72.0)
	max_hp = 30.0
	body_color = Color(0.9, 0.55, 0.25)
	respawns = false


func _ready() -> void:
	super()
	add_to_group("enemies")


func _process(delta: float) -> void:
	super(delta)
	if dead or player == null or not is_instance_valid(player):
		return

	var dx := player.global_position.x - global_position.x
	if absf(dx) > 4.0:
		global_position.x += signf(dx) * Tuning.num("runner_speed", SPEED) * speed_mult * delta

	var player_rect := Rect2(player.global_position - Player.SIZE * 0.5, Player.SIZE)
	if player_rect.intersects(rect_global()):
		player.take_damage(Tuning.num("runner_contact_damage", CONTACT_DAMAGE), global_position.x, "runner")
