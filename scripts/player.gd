extends CharacterBody2D

# ---------------------------------------------------------------------------
# Réglages du personnage — tout se règle ici, ou dans l'Inspector du nœud
# Player (groupes "Course", "Saut", "Gravité") pendant que le jeu tourne.
# ---------------------------------------------------------------------------

@export_group("Course")
## Vitesse horizontale maximale (px/s). Plus haut = course plus rapide.
@export_range(0.0, 800.0, 10.0) var speed: float = 280.0
## Accélération au sol (px/s²). Très haute = vitesse max atteinte presque instantanément.
@export_range(0.0, 10000.0, 100.0) var ground_acceleration: float = 4000.0
## Décélération au sol quand aucune touche n'est pressée (px/s²). Haute = arrêt net.
@export_range(0.0, 10000.0, 100.0) var ground_deceleration: float = 5000.0
## Accélération en l'air (px/s²). Plus basse qu'au sol pour garder un peu d'inertie.
@export_range(0.0, 10000.0, 100.0) var air_acceleration: float = 2200.0
## Décélération en l'air quand aucune touche n'est pressée (px/s²).
@export_range(0.0, 10000.0, 100.0) var air_deceleration: float = 1600.0

@export_group("Saut")
## Vitesse verticale du saut (négatif = vers le haut). Détermine la hauteur maximale.
@export_range(-1200.0, 0.0, 10.0) var jump_velocity: float = -430.0
## Fraction de la vitesse montante conservée quand on relâche "saut" en montée.
## 1.0 = saut fixe ; 0.4 = relâcher tôt coupe fortement le saut.
@export_range(0.0, 1.0, 0.05) var jump_cut_multiplier: float = 0.4
## Coyote time (s) : délai pendant lequel on peut encore sauter après avoir
## quitté une plateforme.
@export_range(0.0, 0.5, 0.01, "s") var coyote_time: float = 0.1
## Mémoire du saut (s) : un appui sur "saut" moins de X secondes avant
## l'atterrissage déclenche le saut au contact du sol.
@export_range(0.0, 0.5, 0.01, "s") var jump_buffer_time: float = 0.12

@export_group("Gravité")
## Gravité pendant la montée (px/s²). Basse = montée plus flottante.
@export_range(0.0, 4000.0, 50.0) var rise_gravity: float = 1100.0
## Gravité pendant la descente (px/s²). Plus haute que rise_gravity = chute plus lourde.
@export_range(0.0, 4000.0, 50.0) var fall_gravity: float = 1750.0
## Vitesse de chute maximale (px/s).
@export_range(0.0, 2000.0, 10.0) var max_fall_speed: float = 850.0

@export_group("Attaque")
## Durée pendant laquelle la zone d'attaque reste active (s).
## Très courte = coup "sec" ; la zone s'éteint ensuite d'elle-même.
@export_range(0.02, 1.0, 0.01, "s") var attack_duration: float = 0.1
## Délai à attendre après la fin d'une attaque avant de pouvoir attaquer (s).
## C'est le garde-fou anti-spam.
@export_range(0.0, 2.0, 0.01, "s") var attack_cooldown: float = 0.3
## Écart entre le centre du joueur et le centre de la zone d'attaque (px).
## La zone est placée de ce côté dans la direction où regarde le personnage.
@export_range(0.0, 64.0, 1.0) var attack_offset_x: float = 20.0

@export_group("Impact")
## Gel de l'image à chaque coup qui touche (s). 0 = pas de gel.
## Très court : ça donne du poids au coup sans casser le rythme.
@export_range(0.0, 0.3, 0.005, "s") var hitstop_duration: float = 0.05

# État interne (pas des réglages) : compteurs des fenêtres coyote et buffer.
var _coyote_timer: float = 0.0
var _jump_buffer_timer: float = 0.0
# Attaque : temps restant d'activation, puis temps restant avant la prochaine attaque.
var _attack_timer: float = 0.0
var _attack_cooldown_timer: float = 0.0
# Cibles déjà touchées par le coup en cours (ids d'instance), pour ne pas les
# toucher plusieurs fois pendant les quelques frames où la zone reste active.
var _hit_in_swing: Array[int] = []
# Direction du regard : 1 = droite, -1 = gauche (sert à placer la zone d'attaque).
var _facing: int = 1

@onready var _attack_hitbox: Area2D = $AttackHitbox


func _ready() -> void:
	_attack_hitbox.position.x = attack_offset_x * _facing
	_deactivate_attack()


func _physics_process(delta: float) -> void:
	var on_floor := is_on_floor()

	# Coyote time : on recharge la fenêtre tant qu'on est au sol, sinon elle s'écoule.
	if on_floor:
		_coyote_timer = coyote_time
	else:
		_coyote_timer = maxf(_coyote_timer - delta, 0.0)

	# Mémoire du saut : on note l'appui, puis le compteur s'écoule.
	if Input.is_action_just_pressed("saut"):
		_jump_buffer_timer = jump_buffer_time
	else:
		_jump_buffer_timer = maxf(_jump_buffer_timer - delta, 0.0)

	# Saut : uniquement si on est au sol ou encore dans la fenêtre coyote.
	# C'est ce qui empêche tout double saut.
	if _jump_buffer_timer > 0.0 and _coyote_timer > 0.0:
		velocity.y = jump_velocity
		_jump_buffer_timer = 0.0
		_coyote_timer = 0.0

	# Saut variable : relâcher "saut" pendant la montée casse la vitesse verticale.
	if Input.is_action_just_released("saut") and velocity.y < 0.0:
		velocity.y *= jump_cut_multiplier

	# Gravité asymétrique (plus forte en descente) + plafond de vitesse de chute.
	if not on_floor:
		var gravity: float = rise_gravity if velocity.y < 0.0 else fall_gravity
		velocity.y = minf(velocity.y + gravity * delta, max_fall_speed)

	# Course : on rapproche la vitesse horizontale de la cible avec l'accélération
	# ou la décélération adaptée (sol/air, avec ou sans input).
	var direction := Input.get_axis("gauche", "droite")
	var accel: float
	if on_floor:
		accel = ground_acceleration if not is_zero_approx(direction) else ground_deceleration
	else:
		accel = air_acceleration if not is_zero_approx(direction) else air_deceleration
	velocity.x = move_toward(velocity.x, direction * speed, accel * delta)

	# Regard : on ne met la direction à jour que sur un appui, pour que la zone
	# d'attaque reste du bon côté quand le personnage s'arrête.
	if not is_zero_approx(direction):
		_facing = 1 if direction > 0.0 else -1
		_attack_hitbox.position.x = attack_offset_x * _facing

	_update_attack(delta)

	move_and_slide()


func _update_attack(delta: float) -> void:
	_attack_cooldown_timer = maxf(_attack_cooldown_timer - delta, 0.0)

	# Fenêtre active : elle s'écoule puis la zone se coupe toute seule.
	if _attack_timer > 0.0:
		_attack_timer = maxf(_attack_timer - delta, 0.0)
		if _attack_timer <= 0.0:
			_deactivate_attack()
		else:
			_hit_overlapping_targets()

	# On ne peut relancer une attaque que si le délai est écoulé.
	if Input.is_action_just_pressed("attack") and _attack_cooldown_timer <= 0.0:
		_activate_attack()


## Touche chaque cible présente dans la zone d'attaque, une seule fois par coup.
func _hit_overlapping_targets() -> void:
	for area in _attack_hitbox.get_overlapping_areas():
		if area.get_instance_id() in _hit_in_swing:
			continue
		# La zone de dégâts de l'ennemi est un enfant du nœud qui gère ses PV.
		var target := area.get_parent()
		if target != null and target.has_method("take_damage"):
			_hit_in_swing.append(area.get_instance_id())
			target.take_damage(1, _facing)
			_apply_hitstop()


## Gel de l'image très bref au moment de l'impact. C'est le joueur qui le gère
## (il n'est jamais libéré) pour que le temps soit toujours relancé, même si
## l'ennemi meurt sur ce coup.
func _apply_hitstop() -> void:
	if hitstop_duration <= 0.0:
		return

	Engine.time_scale = 0.0
	# ignore_time_scale = true : le minuteur doit avancer même à time_scale 0.
	await get_tree().create_timer(hitstop_duration, true, false, true).timeout
	Engine.time_scale = 1.0


func _activate_attack() -> void:
	_attack_timer = attack_duration
	_attack_cooldown_timer = attack_duration + attack_cooldown
	_hit_in_swing.clear()
	_attack_hitbox.set_deferred("monitoring", true)
	_attack_hitbox.visible = true


func _deactivate_attack() -> void:
	_attack_timer = 0.0
	_attack_hitbox.set_deferred("monitoring", false)
	_attack_hitbox.visible = false
