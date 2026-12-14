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

# État interne (pas des réglages) : compteurs des fenêtres coyote et buffer.
var _coyote_timer: float = 0.0
var _jump_buffer_timer: float = 0.0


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

	move_and_slide()
