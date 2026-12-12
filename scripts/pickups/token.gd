class_name Token
extends Node2D
## The currency of the game: a round green microchip (tools/art/generate_token.py). Tokens lie about the levels (the "token" tile, see Level) and drop out of an AI Bro when it is defeated
## (drop()); the player picks them up by touching them (a token close to the player is drawn in), they go into the Wallet, and the shop (ShopPanel) spends them.
##
##   Token.drop(get_parent(), bro.global_position, Token.PER_BRO)

# VALUE: how many Tokens one picked-up token is worth. PER_BRO: how many a defeated AI Bro drops.
const VALUE := 1
const PER_BRO := 3

# SCALE: the size of the picture on screen (a multiple of its 70 px). ART_RADIUS: the radius (px) of the coin in the picture (tools/art/generate_token.py: DISC_RADIUS). SPIN_SPEED: how fast it
# turns on its up-and-down axis (radians per second; 0 = it stays flat).
# THICKNESS: how thick the coin is (px on screen): turning, it shows a rim this wide, so it is not paper thin. RIM_COLOR: the colour of the rim.
# MIN_WIDTH: the narrowest (px) the coin is drawn, edge on.
const MIN_WIDTH := 0.5

# BOB_HEIGHT / BOB_SPEED: how far (px) and how fast (radians per second) it floats up and down when it lies in the level.
const SCALE := 0.7
const ART_RADIUS := 22.0
const SPIN_SPEED := 3.0
const THICKNESS := 4.5
const RIM_COLOR := Color(0.31, 0.78, 0.45)

# RIDGES: how many ridges the milled edge shows (they are across the rim, in
# the thickness); RIDGE_REACH: how much of the rim's height they cover (1 = all); RIDGE_COLOR / RIDGE_WIDTH: their colour and thickness.
const RIDGES := 7
const RIDGE_REACH := 0.92
const RIDGE_COLOR := Color(0.2, 0.6, 0.34)
const RIDGE_WIDTH := 1.0
const BOB_HEIGHT := 3.0
const BOB_SPEED := 3.0

# DROP_SPEED_X / DROP_SPEED_Y: the (least, most) sideways and upward speed (px per second) a dropped token flies out with. GRAVITY: how fast it falls (px per second squared).
# BOUNCE_KEEP: how much of its fall speed it keeps when it first lands (it bounces once, then rests). REST_ABOVE: how far (px) above the ground its middle rests.
const DROP_SPEED_X := Vector2(40.0, 170.0)
const DROP_SPEED_Y := Vector2(240.0, 360.0)
const GRAVITY := 1400.0
const BOUNCE_KEEP := 0.35
const REST_ABOVE := 16.0

# RADIUS: how far (px) round its middle counts as touching. MAGNET_RANGE: how near (px) the player's middle must be for the token to be drawn in; MAGNET_SPEED: how fast (px per second) it
# flies to the player then, and MAGNET_ACCELERATION how quickly it gets there.
const RADIUS := 16.0
const MAGNET_RANGE := 110.0
const MAGNET_SPEED := 260.0
const MAGNET_ACCELERATION := 900.0

# SEEN_MARGIN: how far (px) outside the screen a token still counts as seen. One further off is not redrawn or bobbed: a level holds dozens of tokens, and redrawing them all
# every step made phones stutter.
const SEEN_MARGIN := 120.0

# POPUP_COLOR: the colour of the "+1" that floats up when a token is picked up. LIFE_POPUP_OFFSET: where (from the player's feet) the "+1 life" floats up from: above their head.
const POPUP_COLOR := Color(0.5, 1.0, 0.65)
const LIFE_POPUP_OFFSET := Vector2(0.0, -Player.BODY_SIZE.y - 14.0)

# The look of this kind of token: the picture (a tile picture), and the colours of its rim and its milled edge. A HealthPickup is a token of another colour.
var texture_name := "token"
var rim_color := RIM_COLOR
var ridge_color := RIDGE_COLOR

var _velocity := Vector2.ZERO
var _falling := false
var _bounced := false
var _t := 0.0
var _home := Vector2.ZERO
var _magnet_speed := 0.0
var _texture: Texture2D
var _collected := false


## Put a token that lies where it is, bobbing, at the world position `at` (the middle of the token).
static func place(parent: Node, at: Vector2) -> Token:
	var token := Token.new()
	token.position = at
	parent.add_child(token)
	return token


## `count` tokens fly out of the world position `at` in every direction and fall to the ground.
static func drop(parent: Node, at: Vector2, count: int) -> void:
	for i in count:
		var token := Token.new()
		token.position = at
		token._falling = true
		token._velocity = Vector2(randf_range(DROP_SPEED_X.x, DROP_SPEED_X.y) * (1.0 if randf() < 0.5 else -1.0), -randf_range(DROP_SPEED_Y.x, DROP_SPEED_Y.y))
		parent.add_child(token)


func _ready() -> void:
	z_index = 2
	add_to_group(Groups.TOKENS)
	_home = position
	_t = _home.x * 0.01                       # each token spins and bobs at its own phase
	_texture = SpriteLibrary.tile(texture_name)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR


func _physics_process(delta: float) -> void:
	if _collected:
		return
	_t += delta
	var seen := is_seen()
	if seen:
		queue_redraw()
	var player := _player_near()
	if player != null:
		if _touches(player):
			_collect(player)
			return
		_fly_to(player, delta)
		return
	_magnet_speed = 0.0
	if _falling:
		_fall(delta)
	elif seen:
		position = _home + Vector2(0.0, sin(_t * BOB_SPEED) * BOB_HEIGHT)


## True while the token is on the screen or within SEEN_MARGIN of it.
func is_seen() -> bool:
	return get_viewport_rect().grow(SEEN_MARGIN).has_point(get_global_transform_with_canvas().origin)


## The player if one is within MAGNET_RANGE of this token's middle (or touching it), else null.
func _player_near() -> Player:
	for p in get_tree().get_nodes_in_group(Groups.PLAYER):
		var player := p as Player
		if player != null and _wants(player) and global_position.distance_to(_body_middle(player)) <= MAGNET_RANGE:
			return player
	return null


func _body_middle(player: Player) -> Vector2:
	return player.global_position - Vector2(0.0, Player.BODY_SIZE.y / 2.0)


## True if the token's disc touches the player's body (the vehicle's, in one).
func _touches(player: Player) -> bool:
	var vehicle_scale := Mech.SIZE_IN_PLAYERS if player.mech != null else 1.0
	var size := Vector2(player.half_width() * 2.0, Player.BODY_SIZE.y * vehicle_scale)
	var body := Rect2(player.global_position - Vector2(size.x / 2.0, size.y), size)
	return body.grow(RADIUS).has_point(global_position)


## Drawn in towards the player's middle, faster and faster.
func _fly_to(player: Player, delta: float) -> void:
	_magnet_speed = minf(_magnet_speed + MAGNET_ACCELERATION * delta, MAGNET_SPEED * 3.0) if _magnet_speed > 0.0 else MAGNET_SPEED
	position = position.move_toward(_body_middle(player), _magnet_speed * delta)
	_home = position
	_falling = false


## The flight of a dropped token: it falls, bounces once on the ground and then rests where it is.
func _fall(delta: float) -> void:
	_velocity.y += GRAVITY * delta
	var from := global_position
	var to := from + _velocity * delta
	var query := PhysicsRayQueryParameters2D.create(from, to + Vector2(0.0, REST_ABOVE), PhysicsLayers.WORLD)
	var hit := get_world_2d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		global_position = to
		return
	var normal: Vector2 = hit["normal"]
	global_position = (hit["position"] as Vector2) + normal * REST_ABOVE
	if normal.y < -0.5 and not _bounced:
		_bounced = true
		_velocity = Vector2(_velocity.x * 0.5, -_velocity.y * BOUNCE_KEEP)
		return
	_falling = false
	_home = global_position


## The coin turning on its up-and-down axis, as a solid: two faces (the picture, mirrored on the back) THICKNESS apart with a rim between them. Seen edge on it is a thin bar, not a line.
func _draw() -> void:
	if _texture == null:
		return
	var angle := _t * SPIN_SPEED
	var face := cos(angle)                                   # how wide the face is (1 flat to the viewer, 0 edge on; negative: the back shows)
	var radius := ART_RADIUS * SCALE
	var depth := THICKNESS / 2.0 * sin(angle)                  # how far the front face is to one side of the middle (and the back face to the other)
	var squeeze := maxf(absf(face), MIN_WIDTH / radius)          # (never nothing)
	var front := Vector2(depth, 0.0)
	var back := Vector2(-depth, 0.0)
	var half_band := absf(depth)
	draw_rect(Rect2(-half_band, -radius, half_band * 2.0, radius * 2.0), rim_color)         # the band between the two faces
	for side in [front, back]:                              # and the rim of each face: an ellipse as wide as the face
		draw_set_transform(side, 0.0, Vector2(squeeze, 1.0))
		FlatShapes.disc(self, Vector2.ZERO, radius, rim_color)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var visible_face := front if face >= 0.0 else back
	var far_face := back if face >= 0.0 else front
	if half_band > 0.5:                                      # the milled edge: small ridges across the wall of the coin, from the near face's edge to the far face's, close together near the top and bottom as they go round
		var wall_side := signf(far_face.x - visible_face.x)
		for k in RIDGES:
			var y := sin((float(k) + 0.5) / RIDGES * PI - PI / 2.0) * radius * RIDGE_REACH
			var reach := squeeze * sqrt(maxf(radius * radius - y * y, 0.0))
			draw_line(Vector2(visible_face.x + wall_side * reach, y), Vector2(far_face.x + wall_side * reach, y), ridge_color, RIDGE_WIDTH)
	draw_set_transform(visible_face, 0.0, Vector2(face * SCALE, SCALE))
	draw_texture(_texture, -_texture.get_size() / 2.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _collect(player: Player) -> void:
	_collected = true
	remove_from_group(Groups.TOKENS)
	_award(player)
	Sfx.play(get_tree(), Sfx.CLICK)
	queue_free()


## What picking it up gives. A token is a coin: it goes in the wallet, and every thousand picked up give a life (the "+1" of that floats up above the player's head). A kind of token that is
## something else (HealthPickup) does its own.
func _award(player: Player) -> void:
	GameStats.coin_collected(VALUE, player.global_position + LIFE_POPUP_OFFSET)
	ScorePopups.add_text("+%d" % VALUE, global_position, POPUP_COLOR)


## True if this player may pick it up (a pickup that is only wanted when it can be used says no otherwise).
func _wants(_player: Player) -> bool:
	return true
