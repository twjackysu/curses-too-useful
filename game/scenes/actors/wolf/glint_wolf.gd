class_name GlintWolf
extends Node3D
## 「會走的金光」（docs/story/chapter-1-expanded.md，阿展說的那一個）：齒間卡著一截發光金屬的瘴氣狼。不打人——
## 一開始在野果灌木邊低頭聞；諾恩走近（NOTICE 公尺內）牠就沿著路線小跑；離太遠（WAIT 公尺外）坐下來回頭等；
## 經過野果灌木（sniff_at 的那幾個點）停下來低頭聞幾秒，讓人跟得上；走到最後一點（詛咒寶箱前面）咳兩下，
## 把金屬吐到諾恩那一邊的地上，再往前小跑進霧裡、淡掉不見。
## 路上被砍到一下：哀叫、金屬掉在原地、跑掉。金屬要怎麼處理由關卡接 dropped（ForestExplore）；
## 走到第幾個點發 leg_reached（關卡記進存檔，讀檔從那裡接著帶路）。
## 外型跟 MiasmaWolf 同一個模型（走路那一段照速度播，聞、坐、咳是 WolfPose 疊上去的），沒有綠光；
## 嘴邊一片會閃的金色光芒（core_flare.gdshader）＋一盞小燈。模型不在就是一個長方的替身。

signal dropped(at: Vector3)
signal leg_reached(leg: int)

const SPEED: float = 3.4
const NOTICE: float = 11.0
const WAIT: float = 15.0
const SNIFF_SEC: float = 3.0
## 走到終點：咳兩下 COUGH_SEC 秒，金屬從嘴裡飛 SPIT_FLY_SEC 秒落在牠與諾恩之間（離牠 SPIT_DIST 公尺）——落地才算掉下來
const COUGH_SEC: float = 0.9
const SPIT_FLY_SEC: float = 0.45
const SPIT_DIST: float = 0.8
## 金屬落地之後往前小跑進霧裡：FLEE_SEC 秒後不見（最後 FADE_SEC 秒淡掉）；被砍到是用跑的
const FLEE_SEC: float = 2.2
const FADE_SEC: float = 0.9
const FLEE_SPEED: float = 4.0
const FLEE_HIT_SPEED: float = 7.5
const TURN_SPEED: float = 8.0
const ARRIVE: float = 0.35
const GLINT_COLOR: Color = Color(1.0, 0.8, 0.3)
## 嘴邊的光芒：多大、平常多亮、每幾秒閃一下（閃的時候亮到幾倍、大到幾倍）
const FLARE_SIZE: float = 0.6
const FLARE_BASE: float = 0.7
const TWINKLE_EVERY: float = 1.6
const TWINKLE_PEAK: Vector2 = Vector2(2.6, 1.7)
const FLARE_SHADER: Shader = preload("res://src/world/core_flare.gdshader")
## 嘴在哪（模型座標）：站著、低頭聞、坐著抬頭——照姿勢的權重在中間移
const MOUTH_UP: Vector3 = Vector3(0, 0.75, -0.8)
const MOUTH_SNIFF: Vector3 = Vector3(0, 0.24, -0.9)
const MOUTH_SIT: Vector3 = Vector3(0, 1.0, -0.6)
## 模型的頭（脖子那一串的最後一節；骨頭名的結尾）與嘴在它的哪裡（整隻的座標方向：往下、往前）
const HEAD_BONE: String = "bone_17"
const MOUTH_FROM_HEAD: Vector3 = Vector3(0, -0.13, -0.16)
## 姿勢換過去多快；坐著時前半身抬多少（弧度）、整隻壓低多少
const POSE_EASE: float = 7.0
const SIT_PITCH: float = 0.38
const SIT_DROP: float = 0.08

## 路線（地面上的點；第一個是牠一開始待的地方）與在哪幾個點停下來聞
var route: Array[Vector3] = []
var sniff_at: PackedInt32Array = []
var target: Node3D
## 下一個要去的點
var leg: int = 1
var started: bool = false
var gone: bool = false
var health: Health
var _sniff_left: float = 0.0
## 走到終點之後咳了多久（<0＝還沒開始咳）
var _cough_t: float = -1.0
var _flee_left: float = 0.0
var _flee_dir: Vector3 = Vector3.FORWARD
var _flee_speed: float = FLEE_SPEED
var _anim: AnimationPlayer
var _pose: WolfPose
var _look: Node3D
var _glint: OmniLight3D
var _flare: MeshInstance3D
var _flare_mat: ShaderMaterial
## 頭那一節骨頭上的掛點（沒有模型時是 null：照 MOUTH_* 擺）
var _mouth: Node3D
## 跑掉的時候避開這一點（寶箱：不要從箱子裡穿過去）
var flee_avoid: Vector3 = Vector3.INF
var _t: float = 0.0
## 現在的樣子：0～1（聞、坐、咳）；沒有模型時也照它擺整隻的俯仰與嘴的位置
var _w_sniff: float = 1.0
var _w_sit: float = 0.0
var _w_cough: float = 0.0


static func create(p_route: Array[Vector3], p_sniff_at: PackedInt32Array, p_target: Node3D, from_leg: int = 1) -> GlintWolf:
	var w := GlintWolf.new()
	w.name = "GlintWolf"
	w.route = p_route
	w.sniff_at = p_sniff_at
	w.target = p_target
	# 讀檔：從上次走到的那一點接著等（諾恩再走近才帶路）
	w.leg = clampi(from_leg, 1, p_route.size() - 1)
	w.position = p_route[w.leg - 1]
	return w


func _ready() -> void:
	_look = PropModels.instance(MiasmaWolf.MODEL)
	if _look == null:
		_look = _stand_in()
	_look.name = "Look"
	add_child(_look)
	var players: Array[Node] = _look.find_children("*", "AnimationPlayer", true, false)
	if not players.is_empty():
		_anim = players[0] as AnimationPlayer
		if _anim.has_animation(MiasmaWolf.WALK_ANIM):
			_anim.get_animation(MiasmaWolf.WALK_ANIM).loop_mode = Animation.LOOP_LINEAR
			_anim.play(MiasmaWolf.WALK_ANIM)
			_anim.speed_scale = 0.0
	var skels: Array[Node] = _look.find_children("*", "Skeleton3D", true, false)
	if not skels.is_empty():
		_pose = WolfPose.new()
		_pose.name = "WolfPose"
		var sk: Skeleton3D = skels[0] as Skeleton3D
		sk.add_child(_pose)
		_pose.setup(sk)
		# 嘴：脖子那一串骨頭的最後一節（頭）——金光跟著它走（低頭聞、咳的時候也在嘴邊）
		var head: int = WolfPose._find(sk, HEAD_BONE)
		if head >= 0:
			var att := BoneAttachment3D.new()
			att.name = "Mouth"
			sk.add_child(att)
			att.bone_idx = head
			_mouth = att
	ContactShadow.attach(self, 1.0, 0.5)
	_glint = OmniLight3D.new()
	_glint.name = "Glint"
	_glint.light_color = GLINT_COLOR
	_glint.light_energy = 3.0
	_glint.omni_range = 5.5
	_glint.shadow_enabled = false
	_glint.light_volumetric_fog_energy = 4.0
	_glint.position = MOUTH_SNIFF
	add_child(_glint)
	_glint.add_child(metal_mesh(0.08))
	_flare = MeshInstance3D.new()
	_flare.name = "Flare"
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	_flare.mesh = quad
	_flare_mat = ShaderMaterial.new()
	_flare_mat.shader = FLARE_SHADER
	_flare_mat.set_shader_parameter("flare_color", GLINT_COLOR)
	_flare_mat.set_shader_parameter("pull", 0.35)
	_flare.material_override = _flare_mat
	_flare.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flare.scale = Vector3.ONE * FLARE_SIZE
	_glint.add_child(_flare)
	health = Health.new(1.0)
	health.name = "Health"
	add_child(health)
	health.damaged.connect(func(_amount: float, _info: Dictionary) -> void: _drop_on_hit())
	add_to_group("damageable")
	if route.size() > leg:
		_face(route[leg] - route[leg - 1], 1.0)


## 那一截發光的金屬（狼嘴邊的、掉在地上的都用它）
static func metal_mesh(size: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = "Metal"
	var box := BoxMesh.new()
	box.size = Vector3(size * 3.2, size, size)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = GLINT_COLOR
	mat.emission_enabled = true
	mat.emission = GLINT_COLOR
	mat.emission_energy_multiplier = 3.0
	box.material = mat
	mi.mesh = box
	mi.rotation = Vector3(0.2, 0.5, 0.3)
	return mi


func is_sniffing() -> bool:
	return _sniff_left > 0.0


## 坐下來回頭等（跟丟了）
func is_waiting() -> bool:
	return _w_sit > 0.5


func is_coughing() -> bool:
	return _cough_t >= 0.0 and not gone


## 聞／坐／咳的權重（測試用）
func pose_weights() -> Vector3:
	return Vector3(_w_sniff, _w_sit, _w_cough)


## 嘴邊那一片光芒這一刻多亮（測試用：一陣一陣地閃）
func flare_strength() -> float:
	return float(_flare_mat.get_shader_parameter("strength"))


func _physics_process(delta: float) -> void:
	_t += delta
	if gone:
		_flee(delta)
		return
	var want := Vector3.ZERO  # 聞、坐、咳
	if _cough_t >= 0.0:
		_cough(delta)
		want.z = 1.0
	elif target == null or not is_instance_valid(target) or leg >= route.size():
		_trot(0.0)
	else:
		want = _lead(delta)
	_blend(want, delta)


## 帶路的那一段：回傳這一刻要的姿勢（聞、坐、咳）
func _lead(delta: float) -> Vector3:
	var to_player: Vector3 = target.global_position - global_position
	to_player.y = 0.0
	var dist: float = to_player.length()
	if not started:
		started = dist < NOTICE
		_trot(0.0)
		# 一開始在灌木邊低頭聞（頭一點一點）
		return Vector3(0.8 + 0.2 * sin(_t * 5.0), 0.0, 0.0)
	if _sniff_left > 0.0:
		_sniff_left -= delta
		_trot(0.0)
		return Vector3(0.8 + 0.2 * sin(_t * 5.0), 0.0, 0.0)
	if dist > WAIT:
		# 跟丟了：坐下來回頭看著他等
		_face(to_player, delta * TURN_SPEED)
		_trot(0.0)
		return Vector3(0.0, 1.0, 0.0)
	if _w_sit > 0.3:
		# 從坐著站起來的那一下先不走
		_trot(0.0)
		return Vector3.ZERO
	var step: Vector3 = route[leg] - global_position
	step.y = 0.0
	if step.length() <= ARRIVE:
		if sniff_at.has(leg):
			_sniff_left = SNIFF_SEC
		leg += 1
		leg_reached.emit(leg)
		if leg >= route.size():
			# 走到終點：轉向諾恩、咳出嘴裡的金屬
			_cough_t = 0.0
		return Vector3.ZERO
	_face(step, delta * TURN_SPEED)
	global_position += step.normalized() * minf(SPEED * delta, step.length())
	_trot(SPEED)
	return Vector3.ZERO


## 咳兩下（脖子一伸一伸），咳完金屬從嘴裡飛出去、落在牠與諾恩之間
func _cough(delta: float) -> void:
	_trot(0.0)
	if target != null and is_instance_valid(target):
		var to_player: Vector3 = target.global_position - global_position
		_face(to_player, delta * TURN_SPEED * 0.5)
	_cough_t += delta
	if _cough_t >= COUGH_SEC:
		_cough_t = -1.0
		_spit()


func _spit() -> void:
	var toward: Vector3 = -global_basis.z
	if target != null and is_instance_valid(target):
		toward = target.global_position - global_position
	toward.y = 0.0
	toward = toward.normalized() if toward.length() > 0.01 else Vector3.FORWARD
	var land: Vector3 = Vector3(global_position.x, 0.0, global_position.z) + toward * SPIT_DIST
	var from: Vector3 = _glint.global_position
	_glint.visible = false
	var piece: MeshInstance3D = metal_mesh(0.08)
	piece.top_level = true
	get_parent().add_child(piece)
	piece.global_position = from
	var fly: Tween = piece.create_tween()
	fly.tween_method(func(k: float) -> void:
		piece.global_position = from.lerp(land + Vector3.UP * 0.1, k) + Vector3.UP * sin(k * PI) * 0.45
		piece.rotation = Vector3(k * 7.0, k * 4.0, k * 5.0), 0.0, 1.0, SPIT_FLY_SEC)
	fly.tween_callback(func() -> void:
		piece.queue_free()
		if is_inside_tree():
			RockDebris.burst(get_parent(), land + Vector3.UP * 0.1, Vector3.UP, 6, 0.05, GLINT_COLOR, Vector2(1.0, 2.5), 2.5)
			dropped.emit(land)
			_leave(-toward, FLEE_SPEED))


## 被砍到一下：哀叫、金屬掉在腳下、往諾恩的反方向跑掉
func _drop_on_hit() -> void:
	if gone or _cough_t >= 0.0:
		return
	_glint.visible = false
	Sfx.play_at(get_parent(), MiasmaWolf.YELP_SFX, global_position + Vector3.UP * 0.6, -4.0)
	var away: Vector3 = -global_basis.z
	if target != null and is_instance_valid(target):
		away = global_position - target.global_position
	dropped.emit(Vector3(global_position.x, 0.0, global_position.z))
	_leave(away, FLEE_HIT_SPEED)


func _leave(dir: Vector3, speed: float) -> void:
	if gone:
		return
	gone = true
	_flee_left = FLEE_SEC
	_flee_speed = speed
	dir.y = 0.0
	_flee_dir = dir.normalized() if dir.length() > 0.01 else -global_basis.z
	if flee_avoid.is_finite():
		# 前面是要避開的東西（寶箱）：往旁邊偏 70°，挑離它遠的那一邊
		var off: Vector3 = Vector3(global_position.x - flee_avoid.x, 0.0, global_position.z - flee_avoid.z)
		if _flee_dir.dot(-off) > 0.0:
			var a: Vector3 = _flee_dir.rotated(Vector3.UP, deg_to_rad(70.0))
			var b: Vector3 = _flee_dir.rotated(Vector3.UP, deg_to_rad(-70.0))
			_flee_dir = a if a.dot(off) > b.dot(off) else b
	remove_from_group("damageable")


## 吐掉之後：轉過去小跑進霧裡，最後淡掉
func _flee(delta: float) -> void:
	_flee_left -= delta
	_face(_flee_dir, delta * TURN_SPEED)
	# 先轉過去（還沒轉到就走得慢）
	var facing: float = maxf((-global_basis.z).dot(_flee_dir), 0.0)
	global_position += _flee_dir * _flee_speed * facing * delta
	_trot(_flee_speed * facing)
	_blend(Vector3.ZERO, delta)
	_fade(clampf(1.0 - _flee_left / FADE_SEC, 0.0, 1.0))
	if _flee_left <= 0.0:
		queue_free()


func _fade(k: float) -> void:
	for g: Node in _look.find_children("*", "GeometryInstance3D", true, false):
		(g as GeometryInstance3D).transparency = k


## 姿勢慢慢換過去；嘴邊的光跟著嘴走、一陣一陣地閃
func _blend(want: Vector3, delta: float) -> void:
	var k: float = clampf(POSE_EASE * delta, 0.0, 1.0)
	_w_sniff = lerpf(_w_sniff, want.x, k)
	_w_sit = lerpf(_w_sit, want.y, k)
	# 咳：兩下一伸一伸
	var cough: float = want.z * absf(sin(_cough_t / COUGH_SEC * TAU)) if _cough_t >= 0.0 else 0.0
	_w_cough = lerpf(_w_cough, cough, clampf(k * 2.0, 0.0, 1.0))
	if _pose != null:
		_pose.weights["sniff"] = _w_sniff
		_pose.weights["sit"] = _w_sit
		_pose.weights["cough"] = _w_cough
	_look.rotation.x = SIT_PITCH * _w_sit - 0.1 * _w_sniff - 0.08 * _w_cough
	_look.position.y = -SIT_DROP * _w_sit
	if _mouth != null:
		# 那一節骨頭在頭頂：往前、往下挪到嘴邊（照整隻的方向；低頭的時候骨頭自己會跟著低）
		_glint.global_position = _mouth.global_position + global_basis * MOUTH_FROM_HEAD
	else:
		_glint.position = MOUTH_UP.lerp(MOUTH_SNIFF, clampf(_w_sniff + _w_cough, 0.0, 1.0)).lerp(MOUTH_SIT, _w_sit)
	var phase: float = fmod(_t, TWINKLE_EVERY)
	var flash: float = exp(-pow((phase - 0.2) / 0.11, 2.0))
	_flare_mat.set_shader_parameter("strength", FLARE_BASE * lerpf(1.0, TWINKLE_PEAK.x, flash))
	_flare.scale = Vector3.ONE * FLARE_SIZE * lerpf(1.0, TWINKLE_PEAK.y, flash)
	_glint.light_energy = 2.4 + 2.2 * flash


func _face(dir: Vector3, k: float) -> void:
	if Vector2(dir.x, dir.z).length() > 0.01:
		rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), minf(k, 1.0))


func _trot(speed: float) -> void:
	if _anim != null:
		_anim.speed_scale = speed / MiasmaWolf.WALK_CLIP_SPEED


static func _stand_in() -> Node3D:
	var root := Node3D.new()
	var body := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.45, 0.5, 1.3)
	var fur := StandardMaterial3D.new()
	fur.albedo_color = Color(0.2, 0.22, 0.5)
	box.material = fur
	body.mesh = box
	body.position = Vector3(0, 0.55, 0)
	root.add_child(body)
	return root
