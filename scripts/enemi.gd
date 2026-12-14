extends CharacterBody2D

# ---------------------------------------------------------------------------
# Ennemi — points de vie, retour visuel/physique et disparition.
# La zone d'attaque du joueur le touche : -1 PV, clignotement blanc, recul.
# À 0 PV, il se retire du jeu.
# ---------------------------------------------------------------------------

@export_group("Points de vie")
## Points de vie au départ. Chaque coup reçu retire 1 point.
@export_range(1, 20, 1) var max_health: int = 3

@export_group("Impact")
## Distance du petit recul dans le sens du coup (px). 0 = pas de recul.
@export_range(0.0, 48.0, 1.0) var knockback_distance: float = 8.0
## Durée du recul (s). Court = à-coup sec.
@export_range(0.05, 0.5, 0.01, "s") var knockback_duration: float = 0.12
## Durée du clignotement blanc (s).
@export_range(0.05, 0.5, 0.01, "s") var flash_duration: float = 0.12

# Points de vie restants (état interne, visible dans l'Inspector en jeu).
var health: int = 0

var _knockback_tween: Tween

@onready var _visual: ColorRect = $ColorRect


func _ready() -> void:
	health = max_health


## Appelé par la zone d'attaque du joueur quand elle touche cet ennemi.
## hit_direction : +1 si le coup vient de la gauche, -1 s'il vient de la droite.
func take_damage(amount: int = 1, hit_direction: int = 1) -> void:
	# Déjà mort (ou coup en double dans le même balayage) : on ignore.
	if health <= 0:
		return

	health = maxi(health - amount, 0)

	if health == 0:
		_die()
		return

	_flash()
	_knockback(hit_direction)


# Clignotement blanc bref : l'ennemi s'éclaire franchement puis revient à sa couleur.
func _flash() -> void:
	_visual.modulate = Color(3.0, 3.0, 3.0, 1.0)
	var tween := create_tween()
	tween.tween_property(_visual, "modulate", Color.WHITE, flash_duration)


# Petit recul dans le sens d'où vient le coup.
func _knockback(hit_direction: int) -> void:
	if knockback_distance <= 0.0:
		return

	# Un nouveau coup remplace le recul en cours au lieu de l'empiler.
	if _knockback_tween != null:
		_knockback_tween.kill()

	var target_x: float = position.x + knockback_distance * signf(float(hit_direction))
	_knockback_tween = create_tween()
	_knockback_tween.tween_property(self, "position:x", target_x, knockback_duration) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _die() -> void:
	# À 0 PV, l'ennemi disparaît de la scène.
	queue_free()
