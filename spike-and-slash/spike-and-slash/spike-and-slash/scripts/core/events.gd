extends Node
## Autoload "Events": bus globale dei segnali di gioco.
## Perk, HUD e nemici ascolteranno questi segnali invece di conoscersi a vicenda.

signal ball_state_changed(old_state: int, new_state: int)
signal ball_hit(kind: String, rally: int)
signal ball_bounced(surface: String, bounces: int)
signal ball_grounded
signal ball_rest
signal rally_changed(rally: int)
signal damage_dealt(target: Node, amount: float, rally: int, bounces: int)
signal target_died(target: Node)
signal player_hp_changed(hp: float, max_hp: float)
signal player_died
signal room_cleared(room_index: int, is_last: bool)
signal perk_picked(perk_id: String)
signal hit_missed
signal player_dashed
signal player_air_jumped
signal player_damaged(amount: float, source: String)
signal run_finished(completed: bool)
