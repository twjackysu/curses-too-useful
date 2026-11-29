class_name PlayerController
extends CharacterBody3D
## 諾恩：第三人稱移動＋越肩鏡頭（docs/design/02-gameplay.md「鏡頭」）。
## 鏡頭架（CameraRig）設 top_level，自己跟隨玩家，避免角色轉身時鏡頭跟著甩。

const WALK_SPEED: float = 3.4
const SPRINT_SPEED: float = 5.8
const ACCEL: float = 12.0
const TURN_SPEED: float = 10.0
const GRAVITY: float = 18.0
const DODGE_SPEED: float = 8.5
const DODGE_TIME: float = 0.35
const DODGE_INVULN: float = 0.25
const DODGE_COOLDOWN: float = 0.2
const MOUSE_SENS: float = 0.0025
const PAD_LOOK_SPEED: float = 2.8
const PAD_DEADZONE: float = 0.15
const PITCH_MIN: float = deg_to_rad(-55.0)
const PITCH_MAX: float = deg_to_rad(40.0)
const CAMERA_HEIGHT: float = 1.6
const FOV_WALK: float = 70.0
const FOV_SPRINT: float = 75.0
## 鎖定（02-gameplay「鏡頭」）：15 公尺外自動解除；挑鏡頭前方 70° 內最近的敵人
const LOCK_RANGE: float = 15.0
const LOCK_CONE_DEG: float = 70.0
const LOCK_PITCH: float = -0.28
## 鎖定目標被牆擋住超過這麼久就解除
const LOCK_BLOCKED_SEC: float = 1.5
## 鎖定中右搖桿／滑鼠往左右甩：換目標
const LOCK_FLICK_PAD: float = 0.75
const LOCK_FLICK_MOUSE: float = 0.12
## 鏡頭距離：探索 3.2 m，戰鬥中（20 公尺內有敵人、未鎖定）拉遠到 4.2 m
const CAMERA_DIST: float = 3.2
const CAMERA_DIST_COMBAT: float = 4.2
const COMBAT_RANGE: float = 20.0
## 過肩偏移：鏡頭在諾恩右後方，諾恩落在畫面左側、街景留在中間。
## 戰鬥中／鎖定時再往右放大一點：鏡頭的視線跟諾恩面對的方向平行，站在他正前方的敵人在畫面上
## 只比他偏右「偏移 ×（1 − 鏡頭到他的距離 ÷ 鏡頭到敵人的距離）」——0.55 m 時敵人的身體中線整個在諾恩背後
## （被打中後仰、變紅都看不到）；1.05 m 時貼身 1.2 m 的敵人中線也露在他右肩外面。
## 右邊有牆時沿著肩膀那條射線收回，不會穿牆。
const SHOULDER_OFFSET: float = 0.85
const SHOULDER_OFFSET_COMBAT: float = 1.05
## 肩膀那條射線離牆至少留這麼多（鏡頭近平面＋SpringArm 的 margin）
const SHOULDER_MARGIN: float = 0.35
## 只擋鏡頭的碰撞層：牆面上沒有碰撞的裝飾（櫥窗裡的瓶子、窗台、門邊的燈）前面放一片只在這一層的牆，
## 鏡頭的 SpringArm 與肩膀的射線會被它擋住，人、敵人、鎖定的視線都不會（他們只看第 1 層）。
const CAMERA_WALL_LAYER: int = 2
## 放回去的速度（m/s）；收回是立即的（被牆擋住時不能慢慢穿過去）
const SHOULDER_EASE: float = 1.6

var yaw: float = 0.0
var pitch: float = -0.18
var invulnerable: bool = false
## 上一次揮擊打中弱點的數量（測試與音效用）
var last_weak_hits: int = 0
## 出手打中人時給自己的狀態來源（data/status/statuses.json 的 sources；空的＝沒有）。
## 【瘴氣生鏽鐵劍】：每砍中一刀給自己微弱中毒＋一層流血＝慢慢回血＋越砍越快；之後換武器就換這個。
var on_hit_source: String = "rusty_sword_cut"
## 這樣給過幾次（測試用）
var on_hit_applied: int = 0
## 目前鎖定的敵人（null＝沒鎖定）；席菈的「打弱點」也打這個
var lock_target: Node3D = null
var lock_blocked: float = 0.0
var _flick_acc: float = 0.0
var _pad_flick_armed: bool = true
var _lock_marker: MeshInstance3D

## 目前的過肩偏移（SpringArm 的 x，m）
var _shoulder: float = SHOULDER_OFFSET
## 對話中要面向的地方（INF＝沒有）；轉得比走路慢，看得出是「轉過去聽她講」
const TALK_TURN_SPEED: float = 6.0
var _talk_point: Vector3 = Vector3.INF
## 開始對話前面向哪（講完轉回去：跟在後面的席菈講完話，他不會一直背對著要走的方向）；NAN＝沒有要轉回去
var _talk_return_yaw: float = NAN
var _dodge_left: float = 0.0
var _dodge_cooldown: float = 0.0
var _dodge_dir: Vector3 = Vector3.ZERO

@onready var _rig: Node3D = $CameraRig
@onready var _pitch_node: Node3D = $CameraRig/Pitch
@onready var _arm: SpringArm3D = $CameraRig/Pitch/SpringArm3D
@onready var _camera: Camera3D = $CameraRig/Pitch/SpringArm3D/Camera3D
@onready var _body: Node3D = $Body
## 諾恩的武器【瘴氣生鏽鐵劍】（docs/story/chapter-1.md）：Tripo 的模型，建置時由 scripts/gen_props.sh 擺成
## 跟 KayKit 雙手劍一樣的大小與原點；Tripo 的檔不在就退回 KayKit 那把（在 git 裡）。握在右手、劍尖朝下垂在身邊。
const SWORD_MODELS: Array[String] = ["tripo/weapon_rusty_miasma_sword", "tripo/weapon_longsword", "kaykit/sword_2handed"]
## 可以拿的武器：模型（照順序找第一個有的）、砍中時給自己的狀態（statuses.json 的來源）、傷害倍率（tuning.json 的 key，沒寫＝1）、
## 劍光的顏色（[外圈, 中間]，沒寫＝鏽色；反轉中一律金色）。
## 拿哪一把記在劇情旗標 WEAPON_FLAG（存檔跟著走）；換武器叫 equip()。
const WEAPONS: Dictionary = {
	"rusty_sword": {"models": SWORD_MODELS, "on_hit": "rusty_sword_cut"},
	"split_blade": {"models": ["tripo/weapon_ominous_split_blade", "tripo/weapon_longsword", "kaykit/sword_2handed"], "on_hit": "split_blade_cut", "damage": "noen.split_blade_damage_mult",
		"trail": [SlashTrail.SPLIT_TINT, SlashTrail.SPLIT_CORE]},
}
const DEFAULT_WEAPON: String = "rusty_sword"
const WEAPON_FLAG: String = "noen.weapon"
var weapon_id: String = DEFAULT_WEAPON
## 下一次刷新詛咒飾品的狀態還有幾秒（_tick_accessory_curse）
var _curse_t: float = 0.0
## 扛著重的東西時走多快的倍數（結尾扛著魔像核心回公會：GuildHall.CARRY_PACE）；1＝平常
var burden: float = 1.0
## true＝這一關不能動手（公會大廳）：出手與釋放的按鍵沒有反應，閃避照常；劍收到背上
var peaceful: bool = false:
	set(value):
		peaceful = value
		sheathe(value)
const SWORD_SCALE: float = 0.42
const SWORD_GRIP: Vector3 = Vector3(0.0, 0.1, 0.0)

var _puppet: Puppet
## 坐著的時候腳下在哪（Vector3.INF＝站著；sit_at）。坐著比站著矮多少（對話的鏡頭往下放）、站起來淡多久
var _seat: Vector3 = Vector3.INF
## 定在原地（stand_at）卻被關卡一步一步挪著走的時候（斷軌：踩著枯木走上橋面、跳下來、走到車尾）腳步照這個速度播（m/s；0＝站著不動）
var seat_walk: float = 0.0
const SIT_POSE: String = "sit"
const SIT_DROP: float = 0.42
const SIT_STAND_BLEND: float = 0.3
signal stood_up
var _weapon: Node3D
var _sword_glow_mat: ShaderMaterial
var _sword_glow: float = 0.0
## 劍尖在 _weapon 座標裡的位置（劍光要知道劍有多長）
var _blade_tip: Vector3 = Vector3.ZERO
## 劍光（SlashTrail）兩條輪流用：出手很快的時候前一刀的還沒淡完
var _trails: Array[SlashTrail] = []
var _trail_i: int = 0
var _trailing: bool = false
## 出手動作的哪一段有劍光（動作時間比例）：拉開到頂（0.16）之後 → 砍到位（0.35）→ 順勢帶過去
const TRAIL_WINDOW: Vector2 = Vector2(0.17, 0.56)
## 每一下劍光從哪裡開始（連段的第幾下）：第二下拉開之後劍尖在左肩上面往前送了 0.08 秒才開始往右掃——
## 那一段在畫面上幾乎不動，十幾段疊在同一個地方，左邊多一小塊比較厚、比較亮的劍光，所以晚一點才開始記
const TRAIL_STARTS: Array[float] = [0.17, 0.25, 0.17]
## 劍砍中的聲音：平常的一刀／收尾那一刀與砍在破綻上（gen_sfx.py 的 cut_hit／cut_heavy）。最後一次響的是哪一聲（測試用）
const HIT_SFX: String = "cut_hit"
const HIT_SFX_HEAVY: String = "cut_heavy"
var last_hit_sfx: String = ""
## 最後一刀停了多久（秒；測試用）
var last_hit_stop: float = 0.0
## 生命（數值在 data/combat/tuning.json 的 noen）；閃避無敵期間不扣血
var health: Health
## 身上的持續狀態。【逆理之器】：落在諾恩身上的全部反轉成增益（StatusEffects.reverses）
var status_effects: StatusEffects
## 吃到狀態那一下的回饋時間軸（紫紅 → 碎裂 → 金光）；Hud 的 ReversalOverlay 每幀讀這個
var reversal_cue: ReversalCue = ReversalCue.new()
## 演過整套反轉的狀態（id → true）、離上一次整套幾秒、現在是不是劍砍中給自己的那一下（`cue_is_quiet` 要的）
const QUIET_REPEAT_SEC: float = 2.0
var _full_cue_ids: Dictionary = {}
var _since_full_cue: float = 999.0
var _applying_weapon: bool = false
## 回血的畫面回饋：回血期間身邊往上飄的綠色光點、喝藥那一下的一小團
var heal_fx: HealMotes
## 可攜藥劑滿血時要先問（PotionBelt 回傳 confirm_full）：UI 接這個訊號跳「還是要喝嗎？」
signal potion_needs_confirm(item_id: String)
## 釋放：把身上反轉中的中毒一次用掉＝毒爆。info：{"seconds" 用掉幾秒, "damage" 每個人扣多少, "hits" 炸到幾個, "kills" 炸倒幾個}
signal released(info: Dictionary)
## 反轉成立時身上那團光的顏色（跟 StatusHud 的金色同一個）
const REVERSAL_GOLD: Color = Color(1.0, 0.82, 0.36)
## 劍的金光：身上有反轉中的狀態時，劍蓋一層金色的光（跟敵人硬撐的紅光同一個 shader）；碎裂那一下最亮，跟著金光一起退回平常的亮度
const SWORD_GLOW_SHADER: Shader = preload("res://src/world/brace_glow.gdshader")
const SWORD_GLOW: float = 0.5
const SWORD_GLOW_FLARE: float = 1.3
const SWORD_GLOW_FADE: float = 3.0
const RELEASE_STATUS: String = "poison"
const RELEASE_SFX: String = "poison_burst"
const RELEASE_DB: float = -1.0
## 放了幾次、最後一次的結果、最後一次的特效（測試、機器人的統計、截圖用）
var release_count: int = 0
var last_release: Dictionary = {}
var last_release_fx: PoisonBurst
## 讀檔／死亡重試：生命照檢查點存的，但至少這個比例（09 第 3 節）
const RESTORE_MIN_HP_RATIO: float = 0.5
## 新版可攜藥劑（快捷鍵 use_item）
const PORTABLE_ITEM: String = "sera_poison_vial"
var _swing_resolved: bool = true
## 連段：這一下是第幾下（0、1、2；最後一下＝收尾的重劈：比較痛、掃得比較寬、夠得比較遠）。
## 上一下收招後 `noen.combo_window` 秒內再出手就接下一下，超過、或挨打，就從第一下重來。
const COMBO_LEN: int = 3
var combo_step: int = 0
var _combo_left: float = 0.0
## 出手往前滑一小步（noen.lunge_dist，0＝不滑）：還剩多遠沒滑、往哪邊、這一次有沒有對準某個敵人
var _lunge_left: float = 0.0
var _lunge_dir: Vector3 = Vector3.ZERO
var _lunge_target: Node3D
## 這一幀自動攻擊挑到的敵人（沒有＝null；出手時對準牠）
var _auto_foe: Node3D
## 滑過幾公尺（測試用）
var lunge_moved: float = 0.0
## 挨打的硬直：被直接打中（不是狀態扣血）的那一下，出到一半的招沒了、`noen.hurt_stun` 秒內不能出手也不能閃、
## 被往打他的人的反方向推 `noen.hurt_push` 公尺、上半身往後仰一下。0＝沒有。
## 沒有這個的話，挨打除了扣血沒有任何代價：站在原地一直按出手，被打中的同一瞬間還在打人。
const HURT_LEAN_DEG: float = 13.0
var hurt_left: float = 0.0
## 這一輩子進過幾次硬直（測試與統計用）
var hurt_count: int = 0
var _hurt_dir: Vector3 = Vector3.ZERO
var _hurt_speed: float = 0.0
var _hurt_tween: Tween
## 提早按也算（`noen.input_buffer` 秒，0＝不記＝劇情那 20 分鐘）：收招、閃避、挨打硬直還沒結束的時候按出手或閃避，
## 記住這麼久，能動的第一幀就出；後按的蓋掉先按的。沒有這個的話，這些時候按的鍵全部被吃掉
## （第 96 輪量到：收招時按的出手、閃到一半按的出手、硬直快結束時按的閃避，三種都沒有反應）。
var _buffered: String = ""
var _buffer_left: float = 0.0
var _shake: float = 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rig.top_level = true
	add_to_group("player")
	add_to_group("heartbeat")
	_puppet = Puppet.new()
	_puppet.name = "Puppet"
	_puppet.character_id = "noen"
	_body.add_child(_puppet)
	_puppet.footfall.connect(func() -> void: footfall(is_on_floor() and _dodge_left <= 0.0 and hurt_left <= 0.0))
	ContactShadow.attach(self, 0.55, 0.5)
	if Game.session.in_story():
		weapon_id = str(Game.session.state.get_flag(WEAPON_FLAG, DEFAULT_WEAPON))
	if not WEAPONS.has(weapon_id):
		weapon_id = DEFAULT_WEAPON
	on_hit_source = str((WEAPONS[weapon_id] as Dictionary)["on_hit"])
	_build_weapon()
	_arm.add_excluded_object(get_rid())
	_arm.collision_mask |= CAMERA_WALL_LAYER
	# 角色（席菈、敵人）不推鏡頭：SpringArm 只撞場景，跟 shoulder_room 同一個規則。
	# 之後才生成的角色（席菈、史萊姆）靠 node_added 補上；用方法連線，玩家釋放時自動斷開
	get_tree().node_added.connect(_on_node_added_for_camera)
	for n: Node in get_tree().root.find_children("*", "CharacterBody3D", true, false):
		_exclude_from_camera(n)
	for n: Node in get_tree().root.find_children("*", "RigidBody3D", true, false):
		_exclude_from_camera(n)
	health = Health.new(CombatTuning.num("noen.max_hp", 100.0))
	health.name = "Health"
	health.invulnerable_check = is_invulnerable
	health.damage_scale = func(_info: Dictionary) -> float: return status_effects.damage_taken_scale()
	health.died.connect(_on_died)
	health.damaged.connect(_on_hurt)
	add_child(health)
	status_effects = StatusEffects.new(StatusRules.load_default(), true)
	status_effects.changed.connect(_on_status_changed)
	reversal_cue.shattered.connect(_on_reversal_shattered)
	heal_fx = HealMotes.attach(self, health)
	if Game.session.in_story():
		_restore_vitals(Game.session.state)
		# 用方法連線：玩家被釋放時自動斷開
		Game.session.saving.connect(_write_vitals)
	yaw = rotation.y
	snap_camera()
	_camera.current = true
	_build_lock_marker()


## 對話開始時轉過去面向這個地方；講完轉回對話前的方向（自己先走了就照平常的往哪走面向哪）。
func talk_to(point: Vector3) -> void:
	_talk_point = point
	if is_nan(_talk_return_yaw):
		_talk_return_yaw = _body.rotation.y


## 講完了、還在轉回對話前的方向
func is_turning_back() -> bool:
	return not is_nan(_talk_return_yaw)


## 一次性的手勢（Puppet 的 reach：伸手摸水晶），先轉過去面向 point
func gesture(action_name: String, point: Vector3) -> void:
	var to_p: Vector3 = point - global_position
	if Vector2(to_p.x, to_p.z).length() > 0.05:
		_body.rotation.y = atan2(-to_p.x, -to_p.z)
	_puppet.play_action(action_name)


## 坐到 spot（腳下的位置：圓木的中線）、面向 face_yaw（弧度）：播坐著的樣子（Puppet 的 sit），對話的鏡頭照坐著的高度。
## 關卡在畫面暗下去的時候叫（直接擺過去，不走過去）。玩家一動就站起來（stand_up，發 stood_up）
func sit_at(spot: Vector3, face_yaw: float) -> void:
	_seat = spot
	global_position = spot
	velocity = Vector3.ZERO
	_body.rotation.y = face_yaw
	_talk_return_yaw = NAN
	_puppet.stop_action()
	_puppet.set_pose(SIT_POSE, 0.0)
	set_meta(TalkCamera.DROP_META, SIT_DROP)
	# 鏡頭也轉到他背後（畫面黑著的時候擺：亮回來是從他肩膀後面看著火與對面的人）
	yaw = face_yaw
	snap_camera()


## 站到 spot、面向 face_yaw 不動（過場用：站到斷軌的車頭旁邊頂住車）——跟坐著一樣整個人定在那裡，stand_up() 放開
func stand_at(spot: Vector3, face_yaw: float) -> void:
	sit_at(spot, face_yaw)
	_puppet.set_pose("", 0.0)
	remove_meta(TalkCamera.DROP_META)


## 定在原地的時候（sit_at、stand_at）整個人被挪到 spot（斷軌：車往下滑一小步，頂著車頭的他跟著退）；給 face_yaw 就順便轉過去
func move_seat(spot: Vector3, face_yaw: float = NAN) -> void:
	if is_seated():
		_seat = spot
		global_position = spot
		if not is_nan(face_yaw):
			_body.rotation.y = face_yaw


func stand_up() -> void:
	if not is_seated():
		return
	_seat = Vector3.INF
	seat_walk = 0.0
	_puppet.set_pose("", SIT_STAND_BLEND)
	remove_meta(TalkCamera.DROP_META)
	stood_up.emit()


func is_seated() -> bool:
	return _seat.is_finite()


## 身體現在面向哪（水平的單位向量）
func facing() -> Vector3:
	return -_body.global_basis.z


## 把輸入（x=左右，y=前後，前為負）依鏡頭水平角度轉成世界方向。純函式，方便測試。
static func move_direction(input: Vector2, camera_yaw: float) -> Vector3:
	var dir := Basis(Vector3.UP, camera_yaw) * Vector3(input.x, 0.0, input.y)
	if dir.length() > 1.0:
		dir = dir.normalized()
	return dir


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var motion: InputEventMouseMotion = event as InputEventMouseMotion
		_add_look(Vector2(-motion.relative.x, -motion.relative.y) * MOUSE_SENS, true)
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func puppet() -> Puppet:
	return _puppet


## 玩家的鏡頭（過場的鏡頭停完要還給它）
func camera() -> Camera3D:
	return _camera


func _add_look(delta_look: Vector2, from_mouse: bool = false) -> void:
	if lock_target != null:
		if from_mouse:
			_flick_acc += delta_look.x
			if absf(_flick_acc) >= LOCK_FLICK_MOUSE:
				# 滑鼠往右甩＝yaw 變小（delta 為負）
				switch_lock(1 if _flick_acc < 0.0 else -1)
				_flick_acc = 0.0
		delta_look.x = 0.0  # 鎖定中水平方向由目標決定
	yaw = wrapf(yaw + delta_look.x, -PI, PI)
	pitch = clampf(pitch + delta_look.y, PITCH_MIN, PITCH_MAX)


func _physics_process(delta: float) -> void:
	var pad := Vector2(Input.get_joy_axis(App.last_pad, JOY_AXIS_RIGHT_X), Input.get_joy_axis(App.last_pad, JOY_AXIS_RIGHT_Y))
	if lock_target != null:
		if _pad_flick_armed and absf(pad.x) >= LOCK_FLICK_PAD:
			switch_lock(1 if pad.x > 0.0 else -1)
			_pad_flick_armed = false
		elif absf(pad.x) < 0.3:
			_pad_flick_armed = true
	_flick_acc *= 0.8
	if pad.length() > PAD_DEADZONE:
		_add_look(-pad * PAD_LOOK_SPEED * delta)
	_update_camera_distance(delta)
	# 狀態只在遊戲時間推進時計時：暫停時整個 physics 停、對話與過場中不推進
	# 站在瘴氣裡越站越多秒、留著毒的回血打幾折（tuning.json 的 noen）
	status_effects.refresh_gain = CombatTuning.num("noen.status_refresh_gain", 0.0)
	status_effects.reversed_scale = CombatTuning.num("noen.reversed_heal_scale", 1.0)
	if not Game.is_player_locked():
		status_effects.tick(delta, health)
	reversal_cue.step(delta)
	_since_full_cue += delta
	_update_sword_glow(delta)
	_update_body_glow()
	# 麻痺被反轉＝出手變快（只有出手，不是整個人變快）；沒反轉的麻痺＝這段時間不能出手
	_puppet.attack_speed = status_effects.attack_speed()
	var input: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var talking: bool = Game.is_player_locked()
	if talking:
		input = Vector2.ZERO
	var dir: Vector3 = move_direction(input, yaw)
	var sprinting: bool = Input.is_action_pressed("sprint") and input.length() > 0.1

	_dodge_cooldown = maxf(_dodge_cooldown - delta, 0.0)
	if not talking and Game.session.in_story() and Input.is_action_just_pressed("use_item") and not health.is_dead():
		use_potion()
	_tick_accessory_curse(delta)
	var want: String = _wanted_action(delta, talking)
	# 不用一下一下點：按住出手鍵就接著砍；自動攻擊（設定）開著的話，身邊有活著的敵人就自己出手、對準最近的那一隻
	_auto_foe = null
	if want == "" and not talking and _puppet.action == "":
		if Settings.auto_attack:
			_auto_foe = auto_target()
		if _auto_foe != null or (Input.is_action_pressed("attack") and not peaceful):
			want = "attack"
	# 坐著（營火旁的圓木）：一推搖桿、要出手／閃避、被打就站起來；不然整個人定在座位上（不被圓木的碰撞推開、不轉身）
	if is_seated():
		if not talking and (input.length() > 0.1 or want != "" or hurt_left > 0.0 or health.is_dead() or Input.is_action_just_pressed(Sera.ASK_ACTION)):
			stand_up()
		else:
			velocity = Vector3.ZERO
			global_position = _seat
			_puppet.set_move_speed(seat_walk)
			_buffered = ""
			return
	if talking:
		pass
	elif hurt_left > 0.0:
		# 挨打的硬直：不能出手、不能閃
		pass
	elif want == "dodge" and _dodge_left <= 0.0 and _dodge_cooldown <= 0.0:
		_buffered = ""
		_dodge_dir = dir if dir.length() > 0.1 else -_body.global_basis.z
		_dodge_dir = _dodge_dir.normalized()
		_dodge_left = DODGE_TIME
		_puppet.play_action("dodge")
		Sfx.play_at(self, "whoosh", global_position + Vector3.UP, -4.0)
	elif want == "release":
		# 釋放不用等收招、閃到一半也能放（只有挨打的硬直中不行）；身上沒有能放的＝這一下沒有作用
		_buffered = ""
		release()
	elif want == "attack" and _puppet.action == "" and not health.is_dead() and not status_effects.blocks_attack():
		_buffered = ""
		start_attack()
	if not talking and Input.is_action_just_pressed("lock_on"):
		toggle_lock()
	_update_lock(delta)
	_update_swing()
	_update_trail()
	if _puppet.action != "attack":
		_combo_left = maxf(_combo_left - delta, 0.0)

	var horizontal := Vector3(velocity.x, 0.0, velocity.z)
	# 挨打被推開的那一步跟出手的滑步一樣：疊在上面、不算「自己在走」。
	# 以前把它當成走路的速度：「往哪走就面向哪」連被推開也算，挨一下整個人就轉過去背對打他的人、臉朝鏡頭，
	# 硬直結束後殘留的速度還會再轉幾幀（Jacky 11/13：「向前面向後面」）。
	var push := Vector3.ZERO
	if hurt_left > 0.0:
		hurt_left -= delta
		push = _hurt_dir * _hurt_speed
		horizontal = Vector3.ZERO
	elif _dodge_left > 0.0:
		_dodge_left -= delta
		invulnerable = _dodge_left > DODGE_TIME - DODGE_INVULN
		horizontal = _dodge_dir * DODGE_SPEED
		if _dodge_left <= 0.0:
			_dodge_cooldown = DODGE_COOLDOWN
			invulnerable = false
	else:
		# 緩速被反轉＝跑得更快（沒反轉的人是變慢）
		var target: Vector3 = dir * (SPRINT_SPEED if sprinting else WALK_SPEED) * status_effects.move_speed_scale() * burden
		horizontal = horizontal.lerp(target, clampf(ACCEL * delta, 0.0, 1.0))
	# 出手的那一小步疊在走路上面，但不記進下一幀的速度（不然滑完還會往前溜）
	var lunge: Vector3 = _lunge_velocity(delta) if _dodge_left <= 0.0 else Vector3.ZERO

	velocity.x = horizontal.x + lunge.x + push.x
	velocity.z = horizontal.z + lunge.z + push.z
	_puppet.set_move_speed(horizontal.length())
	velocity.y = 0.0 if is_on_floor() else velocity.y - GRAVITY * delta
	move_and_slide()
	if lunge != Vector3.ZERO or push != Vector3.ZERO:
		velocity.x = horizontal.x
		velocity.z = horizontal.z
	_sprinting = sprinting

	if not talking:
		_talk_point = Vector3.INF
	if horizontal.length() > 0.3 or lock_target != null:
		_talk_return_yaw = NAN  # 自己走了、鎖定了：照平常的轉法
	if not talking and not is_nan(_talk_return_yaw):
		_body.rotation.y = lerp_angle(_body.rotation.y, _talk_return_yaw, clampf(TALK_TURN_SPEED * delta, 0.0, 1.0))
		if absf(angle_difference(_body.rotation.y, _talk_return_yaw)) < 0.02:
			_talk_return_yaw = NAN
	elif talking and _talk_point.is_finite():
		# 對話中轉過去面向講話的對象（TalkCamera 開場時叫 talk_to）
		var to_p: Vector3 = _talk_point - global_position
		if Vector2(to_p.x, to_p.z).length() > 0.05:
			_body.rotation.y = lerp_angle(_body.rotation.y, atan2(-to_p.x, -to_p.z), clampf(TALK_TURN_SPEED * delta, 0.0, 1.0))
	elif lock_target != null and _dodge_left <= 0.0 and not sprinting and not talking:
		var to_t: Vector3 = lock_target.global_position - global_position
		_body.rotation.y = lerp_angle(_body.rotation.y, atan2(-to_t.x, -to_t.z), clampf(TURN_SPEED * delta, 0.0, 1.0))
	elif swing_holds_facing():
		# 出手到判定之前對著這一下瞄的人，不跟著走路的方向轉
		var to_s: Vector3 = _lunge_target.global_position - global_position
		if Vector2(to_s.x, to_s.z).length() > 0.05:
			_body.rotation.y = atan2(-to_s.x, -to_s.z)
	elif horizontal.length() > 0.3:
		var face: float = atan2(-horizontal.x, -horizontal.z)
		_body.rotation.y = lerp_angle(_body.rotation.y, face, clampf(TURN_SPEED * delta, 0.0, 1.0))

	var fov_target: float = FOV_SPRINT if sprinting else FOV_WALK
	_camera.fov = lerpf(_camera.fov, fov_target, clampf(4.0 * delta, 0.0, 1.0))
	_follow_rig(delta)


## 腳步聲：人偶的腳落地的那一刻（Puppet.footfall）踏一步，所以聲音跟畫面上的腳對得上；聲音照關卡的地面
## （關卡的 `footstep_surface(位置)`：土、石、木；沒有就當石頭）。閃避、挨打、騰空時不踏。
const STEP_DB: float = -13.0
const SPRINT_STEP_DB: float = -9.0
const STEP_SURFACES: PackedStringArray = Footsteps.SURFACES
var footsteps: Footsteps = Footsteps.new(STEP_DB, SPRINT_STEP_DB)
var _sprinting: bool = false
var step_count: int:
	get:
		return footsteps.count
var last_step_surface: String:
	get:
		return footsteps.last_surface


## 人偶的一隻腳落地了。grounded＝人在地上而且是自己在走（不是閃避、被推開）。回傳有沒有出聲。
func footfall(grounded: bool) -> bool:
	if not grounded:
		return false
	footsteps.stomp(self, _sprinting)
	return true


func footstep_surface() -> String:
	return Footsteps.surface_at(self)


## 戴著的詛咒飾品（Gear.accessory_curse）：每 Gear.CURSE_REFRESH_SEC 秒再給自己一次它的狀態（一直都在身上；諾恩是回血）
func _tick_accessory_curse(delta: float) -> void:
	_curse_t -= delta
	if _curse_t > 0.0:
		return
	refresh_accessory_curse()


## 馬上照現在戴著的飾品給一次（裝備面板戴上的那一刻叫；沒戴就什麼都不做）
func refresh_accessory_curse() -> void:
	_curse_t = Gear.CURSE_REFRESH_SEC
	if not Game.session.in_story() or status_effects == null or health.is_dead():
		return
	var src: String = Gear.new(Game.session.state).accessory_curse()
	if src != "":
		status_effects.apply_source(src)


## 新版：喝可攜藥劑。回傳 PotionBelt.use 的結果；滿血時發 potion_needs_confirm（confirmed=true 再喝一次）。
func use_potion(confirmed: bool = false) -> String:
	var result: String = PotionBelt.new(Game.session.state).use(PORTABLE_ITEM, status_effects, health, confirmed)
	match result:
		"used":
			Sfx.play_at(self, "glass_clink", global_position + Vector3.UP * 1.3, -7.0)
			if heal_fx != null:
				heal_fx.burst()
		"confirm_full":
			potion_needs_confirm.emit(PORTABLE_ITEM)
	return result


## 讀檔、死亡重試時從存檔拿回生命與狀態（不補滿、不清掉身上的狀態；生命至少一半）
func _restore_vitals(st: GameState) -> void:
	status_effects.load_array(st.statuses)
	health.hp = restored_hp(st.vitals.get("hp", null), health.max_hp)


static func restored_hp(saved: Variant, max_hp: float) -> float:
	if not (saved is float or saved is int):
		return max_hp
	return clampf(float(saved), max_hp * RESTORE_MIN_HP_RATIO, max_hp)


func _write_vitals(st: GameState) -> void:
	st.vitals["hp"] = health.hp
	st.statuses = status_effects.to_array()


## 被直接打中。狀態扣血（中毒）不走這裡。死的那一下不算（倒下的動作接手）。
func _on_hurt(_amount: float, info: Dictionary) -> void:
	var stun: float = CombatTuning.num("noen.hurt_stun", 0.0)
	if stun <= 0.0 or health.is_dead():
		return
	hurt_left = stun
	hurt_count += 1
	Rumble.pulse(get_tree(), Rumble.HURT)
	# 出到一半的招沒了：還沒判定的那一下不會打出去
	if _puppet.action == "attack":
		_puppet.action = ""
		_puppet.action_time = 0.0
	_swing_resolved = true
	_lunge_left = 0.0
	_combo_left = 0.0
	var src: Node3D = info.get("source") as Node3D
	var away: Vector3 = global_position - src.global_position if src != null and is_instance_valid(src) else _body.global_basis.z
	away.y = 0.0
	_hurt_dir = away.normalized() if away.length() > 0.01 else _body.global_basis.z
	_hurt_speed = CombatTuning.num("noen.hurt_push", 0.0) / stun
	if _hurt_tween != null:
		_hurt_tween.kill()
	# 往被推的方向仰（身體不轉）：正面挨打往後仰、背後挨打往前撲、側面挨打往旁邊倒
	var lean: Vector2 = hurt_lean(_body.global_rotation.y, _hurt_dir)
	_hurt_tween = create_tween()
	_hurt_tween.tween_property(_body, "rotation_degrees:x", lean.x, stun * 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_hurt_tween.parallel().tween_property(_body, "rotation_degrees:z", lean.y, stun * 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_hurt_tween.tween_property(_body, "rotation_degrees:x", 0.0, stun * 0.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_hurt_tween.parallel().tween_property(_body, "rotation_degrees:z", 0.0, stun * 0.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


## 挨打時身體往哪邊仰（度；x＝繞自己的 X 軸、y＝繞自己的 Z 軸）。body_yaw＝身體的水平角度，push＝被推的方向（世界座標）。
## 身體的正面是 −Z：被往背後（+Z）推＝繞 X 正轉＝往後仰；被往右（+X）推＝繞 Z 負轉＝往右倒。純函式，方便測試。
static func hurt_lean(body_yaw: float, push: Vector3) -> Vector2:
	var local: Vector3 = Basis(Vector3.UP, body_yaw).inverse() * push
	local.y = 0.0
	if local.length() < 0.001:
		return Vector2(HURT_LEAN_DEG, 0.0)
	local = local.normalized()
	return Vector2(local.z, -local.x) * HURT_LEAN_DEG


func _on_died() -> void:
	if _hurt_tween != null:
		_hurt_tween.kill()
		_hurt_tween = null
	hurt_left = 0.0
	_body.rotation_degrees.z = 0.0
	var t := create_tween()
	t.tween_property(_body, "rotation_degrees:x", -85.0, 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	Game.on_player_died()


## 鎖定／解除。回傳鎖定後的目標（解除或找不到時為 null）。
func toggle_lock() -> Node3D:
	if lock_target != null:
		lock_target = null
	else:
		var cam_fwd: Vector3 = Basis(Vector3.UP, yaw) * Vector3.FORWARD
		lock_target = pick_lock_target(global_position, cam_fwd, get_tree().get_nodes_in_group("enemies"))
	return lock_target


## 挑鎖定目標：鏡頭前方 LOCK_CONE_DEG 內、LOCK_RANGE 內，角度與距離加權最小者；前方沒有就挑最近的。純函式。
static func pick_lock_target(origin: Vector3, cam_forward: Vector3, candidates: Array) -> Node3D:
	var best: Node3D = null
	var best_score: float = INF
	var nearest: Node3D = null
	var nearest_d: float = INF
	for c: Variant in candidates:
		var n: Node3D = c as Node3D
		if n == null or not lockable(n):
			continue
		var d := Vector3(n.global_position.x - origin.x, 0.0, n.global_position.z - origin.z)
		var dist: float = d.length()
		if dist > LOCK_RANGE:
			continue
		if dist < nearest_d:
			nearest_d = dist
			nearest = n
		var ang: float = rad_to_deg(Vector3(cam_forward.x, 0.0, cam_forward.z).angle_to(d)) if dist > 0.01 else 0.0
		if ang <= LOCK_CONE_DEG:
			var score: float = dist + ang * 0.08
			if score < best_score:
				best_score = score
				best = n
	return best if best != null else nearest


## 換鎖定目標：dir=+1 往畫面右邊、-1 往左邊，挑同一側角度最小的。沒有就維持原目標。
func switch_lock(dir: int) -> Node3D:
	if lock_target == null:
		return null
	var nxt: Node3D = pick_switch_target(global_position, lock_target, dir, get_tree().get_nodes_in_group("enemies"))
	if nxt != null:
		lock_target = nxt
		lock_blocked = 0.0
	return lock_target


static func pick_switch_target(origin: Vector3, current: Node3D, dir: int, candidates: Array) -> Node3D:
	var base := Vector3(current.global_position.x - origin.x, 0.0, current.global_position.z - origin.z)
	if base.length() < 0.01:
		return null
	var best: Node3D = null
	var best_ang: float = INF
	for c: Variant in candidates:
		var n: Node3D = c as Node3D
		if n == null or n == current or not lockable(n):
			continue
		var d := Vector3(n.global_position.x - origin.x, 0.0, n.global_position.z - origin.z)
		if d.length() > LOCK_RANGE or d.length() < 0.01:
			continue
		# signed_angle_to 繞 +Y：正＝往左（逆時針），右邊是負
		var ang: float = base.signed_angle_to(d, Vector3.UP)
		var side_ok: bool = ang < -0.01 if dir > 0 else ang > 0.01
		if side_ok and absf(ang) < best_ang:
			best_ang = absf(ang)
			best = n
	return best


## 目標與諾恩之間是否被擋住（胸口高度的射線打到別的東西）。
func lock_line_blocked(target: Node3D) -> bool:
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var from: Vector3 = global_position + Vector3.UP * 1.3
	var to: Vector3 = target.global_position + Vector3.UP * 1.2
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.collision_mask &= ~CAMERA_WALL_LAYER
	var ex: Array[RID] = [get_rid()]
	if target is CollisionObject3D:
		ex.append((target as CollisionObject3D).get_rid())
	q.exclude = ex
	var hit: Dictionary = space.intersect_ray(q)
	if hit.is_empty():
		return false
	var who: Node = hit.get("collider") as Node
	return not (who != null and (who.is_in_group("heartbeat") or who.is_in_group("enemies")))


func in_combat() -> bool:
	for n: Node in get_tree().get_nodes_in_group("enemies"):
		var e: Node3D = n as Node3D
		if e != null and lockable(e) and e.global_position.distance_to(global_position) <= COMBAT_RANGE:
			return true
	return false


func _update_camera_distance(delta: float) -> void:
	var want: float = CAMERA_DIST_COMBAT if lock_target == null and in_combat() else CAMERA_DIST
	_arm.spring_length = move_toward(_arm.spring_length, want, 2.0 * delta)


func camera_distance() -> float:
	return _arm.spring_length


static func lockable(n: Node3D) -> bool:
	if not is_instance_valid(n) or not n.is_inside_tree():
		return false
	var h: Health = n.get_node_or_null("Health") as Health
	return h == null or not h.is_dead()


func _update_lock(delta: float) -> void:
	if lock_target != null:
		if not lockable(lock_target) or lock_target.global_position.distance_to(global_position) > LOCK_RANGE:
			lock_target = null
		elif lock_line_blocked(lock_target):
			lock_blocked += delta
			if lock_blocked >= LOCK_BLOCKED_SEC:
				lock_target = null
		else:
			lock_blocked = 0.0
	if lock_target == null:
		lock_blocked = 0.0
	if lock_target == null:
		_lock_marker.visible = false
		return
	var d: Vector3 = lock_target.global_position - global_position
	if Vector2(d.x, d.z).length() > 0.3:
		yaw = lerp_angle(yaw, atan2(-d.x, -d.z), clampf(6.0 * delta, 0.0, 1.0))
	pitch = lerpf(pitch, LOCK_PITCH, clampf(3.0 * delta, 0.0, 1.0))
	var h: float = float(lock_target.call("lock_height")) if lock_target.has_method("lock_height") else 2.2
	_lock_marker.global_position = lock_target.global_position + Vector3.UP * h
	_lock_marker.visible = true


func _build_lock_marker() -> void:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.no_depth_test = true
	m.albedo_color = Color(1.0, 0.86, 0.6)
	var prism := PrismMesh.new()
	prism.size = Vector3(0.16, 0.16, 0.02)
	_lock_marker = MeshInstance3D.new()
	_lock_marker.name = "LockMarker"
	_lock_marker.mesh = prism
	_lock_marker.material_override = m
	_lock_marker.rotation_degrees = Vector3(0, 0, 180)  # 倒三角指向目標
	_lock_marker.top_level = true
	_lock_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lock_marker.visible = false
	add_child(_lock_marker)


func is_invulnerable() -> bool:
	return invulnerable or status_effects.is_unstoppable()


## 這一幀玩家要的動作："dodge"／"release"／"attack"／""。剛按下去的優先（同一幀都按＝閃避 → 釋放 → 出手）；沒有的話看有沒有還記著的。
## `noen.input_buffer` 是 0 的時候就是「只有按下去的那一幀算」，跟以前一樣。
func _wanted_action(delta: float, locked: bool) -> String:
	var now: String = ""
	if Input.is_action_just_pressed("dodge"):
		now = "dodge"
	elif not peaceful and release_enabled() and Input.is_action_just_pressed("release"):
		now = "release"
	elif not peaceful and Input.is_action_just_pressed("attack"):
		now = "attack"
	if locked or health.is_dead():
		_buffered = ""
		return now
	if now != "":
		_buffered = now
		_buffer_left = CombatTuning.num("noen.input_buffer", 0.0)
		return now
	if _buffered != "":
		_buffer_left -= delta
		if _buffer_left <= 0.0:
			_buffered = ""
	return _buffered


## 還記著的按鍵（""＝沒有；測試用）
func buffered_action() -> String:
	return _buffered


## 出手到判定之前，身體對著這一下瞄的那個人，不跟著走路的方向轉（`noen.attack_face_lock`，0＝照舊＝劇情）。
## 沒有這個的話：出手的那一刻身體轉向敵人（的滑步），接著 0.19 秒內又被「往哪走就面向哪」轉回去——
## 按著左右或後退出手，判定的時候身體已經偏了 108～173 度，貼著的敵人也打不到（第 96 輪量到）。
func swing_holds_facing() -> bool:
	if _swing_resolved or _puppet.action != "attack" or _lunge_target == null or not is_instance_valid(_lunge_target):
		return false
	return CombatTuning.num("noen.attack_face_lock", 0.0) > 0.0


## 「釋放」這個鍵有沒有作用（`noen.release_enabled`：0＝按了沒有反應）
func release_enabled() -> bool:
	return CombatTuning.num("noen.release_enabled", 0.0) > 0.0


## 現在放出去每個人扣多少（0＝不能放）：身上要有中毒，而且至少剩 burst_min_sec 秒。
func release_power() -> float:
	if not release_enabled() or health == null or health.is_dead() or status_effects == null:
		return 0.0
	if not status_effects.has(RELEASE_STATUS):
		return 0.0
	var secs: float = status_effects.remaining(RELEASE_STATUS)
	if secs < CombatTuning.num("noen.burst_min_sec", 0.5):
		return 0.0
	return minf(secs * CombatTuning.num("noen.burst_per_sec", 8.0), CombatTuning.num("noen.burst_max", 80.0))


## 毒爆：把身上的毒整個用掉（之後就沒有回血了），周圍 burst_radius 公尺內的敵人每個扣「用掉的秒數 × burst_per_sec」。
## 不能放的時候什麼都不做、回傳空的。回傳 {"seconds", "damage", "hits", "kills"}。
func release() -> Dictionary:
	var damage: float = release_power()
	if damage <= 0.0:
		return {}
	var secs: float = status_effects.consume(RELEASE_STATUS)
	var radius: float = CombatTuning.num("noen.burst_radius", 3.0)
	var stagger: float = CombatTuning.num("noen.burst_stagger", 30.0)
	var hits: int = 0
	var kills: int = 0
	for n: Node in get_tree().get_nodes_in_group("damageable"):
		var target: Node3D = n as Node3D
		if target == null or target == self:
			continue
		if Vector2(target.global_position.x - global_position.x, target.global_position.z - global_position.z).length() > radius:
			continue
		var h: Health = target.get_node_or_null("Health") as Health
		if h == null or h.is_dead():
			continue
		if h.apply_damage(damage, {"source": self, "stagger": stagger, "kind": "burst"}):
			hits += 1
			if h.is_dead():
				kills += 1
	var cap: float = maxf(CombatTuning.num("noen.burst_max", 80.0), 1.0)
	last_release_fx = PoisonBurst.create(radius, damage / cap)
	var parent: Node = get_parent() if get_parent() != null else self
	parent.add_child(last_release_fx)
	last_release_fx.global_position = global_position
	Sfx.play_at(parent, RELEASE_SFX, global_position + Vector3.UP, RELEASE_DB, 0.04, 8.0)
	Rumble.pulse(get_tree(), Rumble.BURST)
	if hits > 0:
		Game.hit_stop(CombatTuning.num("feel.hit_stop_kill" if kills > 0 else "feel.hit_stop_weak", 0.08))
	shake(CombatTuning.num("feel.shake_kill", 0.3))
	# 諾恩自己的姿勢：縮一下、兩手甩開。不是 action，不擋接下來的出手
	_puppet.play_release()
	release_count += 1
	last_release = {"seconds": secs, "damage": damage, "hits": hits, "kills": kills}
	released.emit(last_release)
	return last_release


## 自動攻擊要打誰：身邊 `noen.auto_attack_range` 公尺內最近的、活著的敵人；沒有回傳 null。
## 鎖定中只打鎖定的那一隻（夠得到才出手）。
func auto_target() -> Node3D:
	var reach: float = CombatTuning.num("noen.auto_attack_range", 2.3)
	if lock_target != null and is_instance_valid(lock_target):
		return lock_target if _flat_distance_to(lock_target) <= reach else null
	var best: Node3D = null
	var best_d: float = reach
	for n: Node in get_tree().get_nodes_in_group("enemies"):
		var e := n as EnemyActor
		if e == null or e.health == null or e.health.is_dead() or not e.is_in_group("damageable"):
			continue
		var d: float = _flat_distance_to(e)
		if d <= best_d:
			best_d = d
			best = e
	# 可以砍的東西（纏住絞盤的藤、有裂紋的枯木：Choppable）也自己砍——沒有敵人在旁邊的時候
	if best == null:
		for n: Node in get_tree().get_nodes_in_group(Choppable.GROUP):
			var c := n as Node3D
			if c != null and _flat_distance_to(c) <= best_d:
				best_d = _flat_distance_to(c)
				best = c
	return best


func _flat_distance_to(n: Node3D) -> float:
	return Vector2(n.global_position.x - global_position.x, n.global_position.z - global_position.z).length()


func start_attack() -> void:
	combo_step = (combo_step + 1) % COMBO_LEN if _combo_left > 0.0 else 0
	_combo_left = CombatTuning.num("noen.combo_window", 0.0)
	_puppet.attack_variant = combo_step
	_puppet.play_action("attack")
	_swing_resolved = false
	_begin_lunge()


## 出手的那一刻決定往哪裡滑：鎖定的目標 → 身體前方 lunge_seek 公尺內最近的敵人 → 鏡頭前方的（身體馬上轉過去對準他）→ 沒有就不滑。
## 「夠不到」是第 89 輪量到的問題：諾恩出手 1.9 m，拿棍子的 2.3～2.9 m。
func _begin_lunge() -> void:
	_lunge_left = 0.0
	_lunge_target = null
	var dist: float = CombatTuning.num("noen.lunge_dist", 0.0)
	if dist <= 0.0:
		return
	var seek: float = CombatTuning.num("noen.lunge_seek", 3.4)
	# 倒下的不算：屍體還會在場上躺幾秒，不濾掉的話下一刀會轉過去砍屍體，旁邊活著的那一隻反而打不到
	var foes: Array = get_tree().get_nodes_in_group("enemies").filter(func(n: Node) -> bool:
		return not (n is EnemyActor and (n as EnemyActor).health.is_dead()))
	var foe: Node3D = lock_target if lock_target != null and is_instance_valid(lock_target) else lunge_pick(global_position, -_body.global_basis.z, seek, foes)
	# 自動攻擊挑好的那一隻（可能在背後）：直接對準牠，不看身體與鏡頭朝哪
	if _auto_foe != null and is_instance_valid(_auto_foe) and (lock_target == null or not is_instance_valid(lock_target)):
		foe = _auto_foe
	if foe == null:
		# 身體前面沒有人（例如正在往後退）：改看鏡頭前面——玩家看著誰就打誰
		foe = lunge_pick(global_position, Basis(Vector3.UP, yaw) * Vector3.FORWARD, seek, foes)
	if foe == null:
		return
	var to: Vector3 = foe.global_position - global_position
	to.y = 0.0
	if to.length() < 0.05 or to.length() > seek:
		return
	_lunge_target = foe
	_lunge_dir = to.normalized()
	_lunge_left = dist
	_body.rotation.y = atan2(-_lunge_dir.x, -_lunge_dir.z)


## 前方（左右各 75 度）seek 公尺內最近的敵人。純函式。
static func lunge_pick(origin: Vector3, forward: Vector3, seek: float, candidates: Array) -> Node3D:
	var best: Node3D = null
	var best_d: float = seek
	var f := Vector2(forward.x, forward.z).normalized()
	for c: Variant in candidates:
		var n: Node3D = c as Node3D
		if n == null or not is_instance_valid(n):
			continue
		var to := Vector2(n.global_position.x - origin.x, n.global_position.z - origin.z)
		var d: float = to.length()
		if d > best_d or d < 0.05 or f.dot(to / d) < 0.26:
			continue
		best_d = d
		best = n
	return best


## 這一幀滑多少（回傳水平速度）：在命中判定之前滑完；離目標 lunge_stop 公尺以內就不再往前擠。
func _lunge_velocity(delta: float) -> Vector3:
	if _lunge_left <= 0.0 or _puppet.action != "attack" or _swing_resolved:
		_lunge_left = 0.0
		return Vector3.ZERO
	if _lunge_target != null and is_instance_valid(_lunge_target):
		var to: Vector3 = _lunge_target.global_position - global_position
		to.y = 0.0
		if to.length() <= CombatTuning.num("noen.lunge_stop", 1.25):
			_lunge_left = 0.0
			return Vector3.ZERO
		_lunge_dir = to.normalized()
	var window: Vector2 = CombatTuning.pair("noen.strike_window", Vector2(0.35, 0.6))
	var wind_sec: float = maxf(float(Puppet.ACTION_TIME["attack"]) * window.x / maxf(_puppet.attack_speed, 0.01), 0.05)
	var step: float = minf(CombatTuning.num("noen.lunge_dist", 0.0) / wind_sec * delta, _lunge_left)
	_lunge_left -= step
	lunge_moved += step
	return _lunge_dir * (step / maxf(delta, 0.0001))


## 出手：動作進到命中區間（strike_window，動作時間比例）時判定一次。
func _update_swing() -> void:
	if _swing_resolved:
		return
	if _puppet.action != "attack":
		_swing_resolved = true
		return
	var t: float = _puppet.action_time / float(Puppet.ACTION_TIME["attack"])
	var window: Vector2 = CombatTuning.pair("noen.strike_window", Vector2(0.35, 0.6))
	if t >= window.x:
		_swing_resolved = true
		if t <= window.y:
			strike()


## 這一下是不是連段收尾的那一刀
func is_finisher() -> bool:
	return combo_step == COMBO_LEN - 1


## 對前方扇形內所有 damageable 群組的目標砍一刀。回傳命中數。連段收尾的那一刀比較痛、掃得比較寬、夠得比較遠（`noen.finisher_*`）；
## 出手被加速的時候每一刀也比較痛（`noen.haste_damage`）。
func strike() -> int:
	var forward: Vector3 = -_body.global_basis.z
	var finisher: bool = is_finisher()
	var reach: float = CombatTuning.num("noen.strike_range", 1.9) + (CombatTuning.num("noen.finisher_reach", 0.0) if finisher else 0.0)
	var arc: float = CombatTuning.num("noen.finisher_arc_deg" if finisher else "noen.strike_arc_deg", 110.0)
	var damage: float = CombatTuning.num("noen.blunt_damage", 6.0) * (CombatTuning.num("noen.finisher_damage_mult", 1.0) if finisher else 1.0)
	# 出手越快砍得越重：出手加速了多少，傷害就多那麼多的 `noen.haste_damage` 成（1＝一樣多）。
	# 吃了拿錯的那一瓶（出手 ×2.5）一刀就是 2.5 倍——劇本的「超頻一刀秒殺史萊姆」靠這個，不是把史萊姆的血調低
	damage *= 1.0 + (status_effects.attack_speed() - 1.0) * CombatTuning.num("noen.haste_damage", 0.0)
	# 衰弱被反轉＝每一刀更重（每一層多 per_rate）；手上的武器也有自己的倍率
	damage *= status_effects.damage_dealt_scale() * weapon_damage_mult()
	var stagger: float = CombatTuning.num("noen.blunt_stagger", 20.0)
	var weak_damage: float = CombatTuning.num("noen.weak_damage_mult", 2.0)
	var weak_stagger: float = CombatTuning.num("noen.weak_stagger_mult", 2.0)
	# 鷹眼（致盲被反轉）：每一刀都算砍在破綻上——跟砍跪著的敵人同一套（傷害、失衡加倍，比較大的閃光與停頓）
	var eagle: bool = status_effects.strikes_weakpoint()
	var hits: int = 0
	var killed: bool = false
	last_weak_hits = 0
	# 刀痕（SlashMark）要的：劍往哪裡掃、是不是金的。先問好——砍中之後才上身的狀態不算在這一刀
	var cut: Vector3 = blade_sweep()
	var gold: bool = has_reversed_status()
	# 由近到遠砍：一刀掃到好幾隻時，只有最近的那一隻畫收尾的大刀痕（`heavy`），後面的畫平常的大小、暗一點（`echo`）——
	# 每一隻都畫大的，幾道疊在一起畫面中間白成一片，反而看不出砍了誰
	var targets: Array[Node3D] = []
	for n: Node in get_tree().get_nodes_in_group("damageable"):
		var target: Node3D = n as Node3D
		if target == null or target == self:
			continue
		if not in_strike_arc(global_position, forward, target.global_position, reach, arc):
			continue
		if target.get_node_or_null("Health") is Health:
			targets.append(target)
	var here: Vector3 = global_position
	targets.sort_custom(func(a: Node3D, b: Node3D) -> bool: return a.global_position.distance_squared_to(here) < b.global_position.distance_squared_to(here))
	for target: Node3D in targets:
		var h: Health = target.get_node("Health") as Health
		var weak: String = ""
		if target.has_method("weakpoint_exposed_to"):
			weak = str(target.call("weakpoint_exposed_to", global_position))
		if weak == "" and eagle:
			weak = "eagle"
		var k_dmg: float = weak_damage if weak != "" else 1.0
		var k_stg: float = weak_stagger if weak != "" else 1.0
		if h.apply_damage(damage * k_dmg, {"source": self, "stagger": stagger * k_stg, "kind": "blunt", "weak": weak, "cut": cut, "gold": gold, "heavy": finisher and hits == 0, "echo": hits > 0}):
			hits += 1
			if weak != "":
				last_weak_hits += 1
			killed = killed or h.is_dead()
	if hits > 0:
		_apply_on_hit_source()
		var heavy: bool = finisher or last_weak_hits > 0
		last_hit_sfx = HIT_SFX_HEAVY if heavy else HIT_SFX
		Sfx.play_at(self, last_hit_sfx, global_position + forward * reach * 0.7 + Vector3.UP * 0.6, 0.0 if heavy else -2.0)
		var stop_key: String = "feel.hit_stop_kill" if killed else ("feel.hit_stop_weak" if heavy else "feel.hit_stop")
		last_hit_stop = hit_stop_for(CombatTuning.num(stop_key, 0.06), _puppet.attack_speed, CombatTuning.num("feel.hit_stop_max_share", 1.0))
		Game.hit_stop(last_hit_stop)
		shake(CombatTuning.num("feel.shake_kill" if killed or finisher else "feel.shake_hit", 0.2))
		Rumble.pulse(get_tree(), Rumble.KILL if killed else (Rumble.HIT_HEAVY if heavy else Rumble.HIT))
	return hits


## 砍中的打擊停頓（秒）：平常照數值檔，但最多只佔一刀的 max_share（出手 0.55 秒 ÷ 出手速度）——
## 超頻（出手快 2.5 倍、0.22 秒一刀）時砍倒一隻停 0.12 秒會佔掉半刀，連砍起來一頓一頓的。純函式。
static func hit_stop_for(base: float, attack_speed: float, max_share: float) -> float:
	var swing_sec: float = float(Puppet.ACTION_TIME["attack"]) / maxf(attack_speed, 0.01)
	return minf(base, swing_sec * max_share)


## 打中人的那一刻，手上、身上的東西給自己的狀態。同一種狀態只有一份，每次命中只是重新計時。
func _apply_on_hit_source() -> void:
	if on_hit_source == "" or status_effects == null:
		return
	_applying_weapon = true
	var result: String = status_effects.apply_source(on_hit_source)
	_applying_weapon = false
	if result != "ignored":
		on_hit_applied += 1


## 水平面上的扇形判定（不看高度）。純函式。
static func in_strike_arc(origin: Vector3, forward: Vector3, target: Vector3, reach: float, arc_deg: float) -> bool:
	var d := Vector3(target.x - origin.x, 0.0, target.z - origin.z)
	var dist: float = d.length()
	if dist > reach:
		return false
	if dist < 0.3:
		return true
	var f := Vector3(forward.x, 0.0, forward.z)
	if f.length() < 0.001:
		return false
	return f.angle_to(d) <= deg_to_rad(arc_deg * 0.5)


## 狀態剛上身（每一種都走這裡）：開始播回饋，ReversalCue.CURSE_SEC 秒後碎成金光。
## 演過整套的狀態，再上身時如果是自己的劍給的、或離上一次整套不到 QUIET_REPEAT_SEC 秒，演小的（`cue_is_quiet`）。
func _on_status_changed(status_id: String, event: String) -> void:
	if event != "start":
		return
	# 同一下上身兩種狀態（一瓶藥、劍的第一刀）只響一聲：回饋才剛開始（還沒走過任何一幀）就不再播
	var same_moment: bool = reversal_cue.t == 0.0
	reversal_cue.start(cue_is_quiet(_full_cue_ids.has(status_id), _applying_weapon, _since_full_cue))
	if not reversal_cue.quiet:
		_full_cue_ids[status_id] = true
		_since_full_cue = 0.0
	if not same_moment:
		Sfx.play_at(self, "curse_sting", global_position + Vector3.UP, -14.0 if reversal_cue.quiet else -5.0, 0.03)


## 這一次反轉演小的嗎：這種狀態演過整套了，而且是自己的劍給的（停手幾秒又砍，每一刀都可能重新上身），
## 或離上一次整套不到 QUIET_REPEAT_SEC 秒（被史萊姆連續撞、陷阱區連踩）。第一次見到的狀態一定演整套。純函式。
static func cue_is_quiet(seen_full: bool, from_own_weapon: bool, since_full: float) -> bool:
	return seen_full and (from_own_weapon or since_full < QUIET_REPEAT_SEC)


## 碎裂的那一刻：碎裂聲＋身上一團金色光點與金光＋鏡頭輕輕震一下。小的那一次：聲音小、光點少、鏡頭不震、手把不震
func _on_reversal_shattered() -> void:
	var quiet: bool = reversal_cue.quiet
	Sfx.play_at(self, "reversal_shatter", global_position + Vector3.UP, -11.0 if quiet else -1.0, 0.03, 8.0)
	if heal_fx != null:
		heal_fx.burst(REVERSAL_GOLD, 14 if quiet else 48)
	if quiet:
		return
	Rumble.pulse(get_tree(), Rumble.SHATTER)
	shake(CombatTuning.num("feel.reversal_shake", 0.12))


## 鏡頭震動（減少晃動開啟時縮到 reduced_shake_scale）。
func shake(amount: float) -> void:
	var k: float = CombatTuning.num("feel.reduced_shake_scale", 0.25) if Settings.reduce_camera_shake else 1.0
	_shake = maxf(_shake, amount * k)


func shake_amount() -> float:
	return _shake


## 劍背在背上的樣子（胸口的掛點的座標：+X 右、+Y 上、+Z 背後）：劍柄在右肩後上方、劍身斜斜往左下
const SHEATHED_AT: Vector3 = Vector3(0.15, 0.25, 0.17)
const SHEATHED_BLADE: Vector3 = Vector3(-0.45, -0.89, 0.0)


## 收劍（劍掛到背上）／拔劍（回到右手）。劍的節點 −Y 是劍尖的方向、原點在握把。
## 公會大廳整關收著（peaceful）；過場要空出兩隻手的時候關卡也會叫（斷軌：頂住車頭、搖絞盤）
func sheathe(on: bool) -> void:
	if _weapon == null or _puppet == null:
		return
	var holder: Node3D = _puppet.joint("chest") if on else _puppet.hand("R")
	if holder == null or _weapon.get_parent() == holder:
		return
	_weapon.get_parent().remove_child(_weapon)
	holder.add_child(_weapon)
	if on:
		var up: Vector3 = -SHEATHED_BLADE.normalized()
		var back := Vector3(0, 0, 1)
		_weapon.transform = Transform3D(Basis(up.cross(back).normalized(), up, back), SHEATHED_AT)
	else:
		_weapon.transform = Transform3D.IDENTITY


## 劍在背上嗎（公會大廳）
func is_sheathed() -> bool:
	return _weapon != null and _weapon.get_parent() != _puppet.hand("R")


## 右手拿劍（模型掛在手的掛點上）。沒有任何模型檔＝空手（KayKit 的劍在 git 裡，平常不會發生）。
func _build_weapon() -> void:
	var hand: Node3D = _puppet.hand("R")
	if hand == null:
		return
	var names: Array[String] = []
	names.assign((WEAPONS[weapon_id] as Dictionary)["models"] as Array)
	var model: Node3D = PropModels.instance_first(names)
	if model == null:
		return
	_weapon = Node3D.new()
	_weapon.name = "Weapon"
	model.name = "Model"
	model.scale = Vector3.ONE * SWORD_SCALE
	model.rotation_degrees = Vector3(0, 0, 180)
	model.position = SWORD_GRIP
	_weapon.add_child(model)
	hand.add_child(_weapon)
	_sword_glow_mat = ShaderMaterial.new()
	_sword_glow_mat.shader = SWORD_GLOW_SHADER
	_sword_glow_mat.set_shader_parameter("glow_color", REVERSAL_GOLD)
	_sword_glow_mat.set_shader_parameter("fill", 0.4)
	_sword_glow_mat.set_shader_parameter("strength", 0.0)
	for n: Node in model.find_children("*", "GeometryInstance3D", true, false):
		(n as GeometryInstance3D).material_overlay = _sword_glow_mat
	_blade_tip = blade_tip(_weapon)
	if _trails.is_empty():
		for i: int in 2:
			_trails.append(SlashTrail.attach(_body, _blade_now))


## 換一把武器（WEAPONS 的 id）：手上的模型、砍中時給自己的狀態、傷害倍率一起換，並記進劇情旗標（存檔、讀檔跟著走）。
func equip(new_weapon: String) -> void:
	if not WEAPONS.has(new_weapon):
		return
	weapon_id = new_weapon
	on_hit_source = str((WEAPONS[weapon_id] as Dictionary)["on_hit"])
	if Game.session.in_story():
		Game.session.set_flag(WEAPON_FLAG, weapon_id)
	if _weapon != null:
		_weapon.get_parent().remove_child(_weapon)
		_weapon.queue_free()
		_weapon = null
	_build_weapon()


## 手上這把武器的傷害倍率
func weapon_damage_mult() -> float:
	var key: String = str((WEAPONS[weapon_id] as Dictionary).get("damage", ""))
	return CombatTuning.num(key, 1.0) if key != "" else 1.0


## 劍尖在武器節點座標裡的位置：所有網格的外框最長的那一軸上、離手（原點）比較遠的那一頭。純函式。
static func blade_tip(weapon_root: Node3D) -> Vector3:
	var box := AABB()
	var found: bool = false
	for n: Node in weapon_root.find_children("*", "MeshInstance3D", true, false):
		var xf := Transform3D.IDENTITY
		var p: Node3D = n as Node3D
		while p != null and p != weapon_root:
			xf = p.transform * xf
			p = p.get_parent() as Node3D
		var b: AABB = xf * (n as MeshInstance3D).get_aabb()
		box = box.merge(b) if found else b
		found = true
	if not found:
		return Vector3.ZERO
	var axis: int = box.get_longest_axis_index()
	var lo: Vector3 = box.get_center()
	var hi: Vector3 = lo
	lo[axis] = box.position[axis]
	hi[axis] = box.end[axis]
	return hi if hi.length() > lo.length() else lo


## 這一幀手與劍尖在哪裡（世界座標）。從骨架現算，不讀掛點的節點——那個要等這一幀結束才更新。
func _blade_now() -> PackedVector3Array:
	var xf: Transform3D = _puppet.joint_now("hand_R") * _weapon.transform
	return PackedVector3Array([xf.origin, xf * _blade_tip])


## 劍光與揮劍的聲音：動作走到揮的那一段（`trail_window()`）開始記劍的位置、響一聲，過了、或動作被打斷就放手讓劍光淡掉。
## 身上有反轉中的狀態是金的，不然是鏽色；收尾的那一刀最大。
func _update_trail() -> void:
	var t: float = _puppet.action_time / float(Puppet.ACTION_TIME["attack"]) if _puppet.action == "attack" else -1.0
	var window: Vector2 = trail_window(combo_step)
	var swinging: bool = not _trails.is_empty() and t >= window.x and t < window.y
	if swinging and not _trailing:
		_trail_i = (_trail_i + 1) % _trails.size()
		var colors: Array = (WEAPONS[weapon_id] as Dictionary).get("trail", [SlashTrail.RUST_TINT, SlashTrail.RUST_CORE])
		_trails[_trail_i].begin(has_reversed_status(), is_finisher(), colors[0] as Color, colors[1] as Color)
		# 劍劃過空氣的那一聲（沒砍到東西也有）；收尾的那一刀比較低沉、比較大聲
		var swish: AudioStreamPlayer3D = Sfx.play_at(self, "slash", global_position + Vector3.UP * 1.2, -4.0 if is_finisher() else -9.0, 0.08)
		if swish != null and is_finisher():
			swish.pitch_scale *= 0.78
	elif _trailing and not swinging:
		_trails[_trail_i].stop()
	_trailing = swinging


## 連段第 step 下的劍光從動作的哪裡畫到哪裡（動作時間比例）
static func trail_window(step: int) -> Vector2:
	return Vector2(TRAIL_STARTS[clampi(step, 0, TRAIL_STARTS.size() - 1)], TRAIL_WINDOW.y)


## 現在這一刀（或剛揮完的那一刀）的劍光；空手時是 null
func slash_trail() -> SlashTrail:
	return _trails[_trail_i] if not _trails.is_empty() else null


## 劍現在往哪裡掃（世界座標的方向）。看劍光剛記的位置；沒有劍光、或才剛開始揮，就當成從右上往左下劈。
func blade_sweep() -> Vector3:
	var trail: SlashTrail = slash_trail()
	var d: Vector3 = trail.sweep() if trail != null else Vector3.ZERO
	return d if d != Vector3.ZERO else (-_body.global_basis.x - _body.global_basis.y).normalized()


## 身上有沒有反轉中的狀態（任何一種）
func has_reversed_status() -> bool:
	return not status_effects.ids().is_empty()


## 劍上的金光現在多亮（0＝沒亮；測試用）
func sword_glow() -> float:
	return float(_sword_glow_mat.get_shader_parameter("strength")) if _sword_glow_mat != null else 0.0


func _update_sword_glow(delta: float) -> void:
	if _sword_glow_mat == null:
		return
	# 還在紫紅那 0.3 秒的時候先不亮：碎裂那一刻才亮起來
	var cursing: bool = reversal_cue.is_playing() and reversal_cue.t < ReversalCue.CURSE_SEC
	var want: float = SWORD_GLOW if has_reversed_status() and not cursing else 0.0
	_sword_glow = move_toward(_sword_glow, want, delta * SWORD_GLOW_FADE)
	_sword_glow_mat.set_shader_parameter("strength", _sword_glow + SWORD_GLOW_FLARE * reversal_cue.gold())


func weapon() -> Node3D:
	return _weapon


## 霸體無敵（石化被反轉）的時候整個人蓋一層金光：看得出「現在打不動他」。劍有自己的那一層，不蓋。
## 演出的鏡頭（粉碎核心那一刀的側面）裡收成細細的一圈輪廓（calm_body_glow）：整個人金成一座雕像，衣服、臉、劍都看不出來
const BODY_GLOW_FILL: float = 0.1
const BODY_GLOW_RIM: float = 2.4
const BODY_GLOW_CALM_RIM: float = 0.7
const BODY_GLOW_CALM_POWER: float = 3.2
var _body_glow_mat: ShaderMaterial
var _body_glow_on: bool = false


func is_body_glowing() -> bool:
	return _body_glow_on


## 金光收成細的輪廓（on＝true）或照平常（false）。還沒蓋過金光也可以先設（之後蓋上去就是這個樣子）
func calm_body_glow(on: bool) -> void:
	_ensure_body_glow_mat()
	_body_glow_mat.set_shader_parameter("fill", 0.0 if on else BODY_GLOW_FILL)
	_body_glow_mat.set_shader_parameter("rim", BODY_GLOW_CALM_RIM if on else BODY_GLOW_RIM)
	_body_glow_mat.set_shader_parameter("rim_power", BODY_GLOW_CALM_POWER if on else 1.8)


## 金光現在多厚（fill＋rim；測試用）
func body_glow_weight() -> float:
	_ensure_body_glow_mat()
	return float(_body_glow_mat.get_shader_parameter("fill")) + float(_body_glow_mat.get_shader_parameter("rim"))


func _ensure_body_glow_mat() -> void:
	if _body_glow_mat != null:
		return
	_body_glow_mat = ShaderMaterial.new()
	_body_glow_mat.shader = SWORD_GLOW_SHADER
	_body_glow_mat.set_shader_parameter("glow_color", REVERSAL_GOLD)
	_body_glow_mat.set_shader_parameter("fill", BODY_GLOW_FILL)
	_body_glow_mat.set_shader_parameter("rim", BODY_GLOW_RIM)


func _update_body_glow() -> void:
	_set_body_glow(status_effects.is_unstoppable())


func _exit_tree() -> void:
	# 蓋著金光被釋放的話，材質會比身上的網格先沒（引擎報「material is null」）：先拿掉
	_set_body_glow(false)


func _set_body_glow(on: bool) -> void:
	if on == _body_glow_on:
		return
	_body_glow_on = on
	_ensure_body_glow_mat()
	for n: Node in _puppet.find_children("*", "GeometryInstance3D", true, false):
		if _weapon == null or not _weapon.is_ancestor_of(n):
			(n as GeometryInstance3D).material_overlay = _body_glow_mat if on else null


func _process(delta: float) -> void:
	if _shake <= 0.0:
		return
	_shake = maxf(_shake - 2.5 * delta, 0.0)
	var a: float = _shake * _shake
	_camera.h_offset = _rng.randf_range(-1.0, 1.0) * 0.12 * a
	_camera.v_offset = _rng.randf_range(-1.0, 1.0) * 0.12 * a


func _follow_rig(delta: float) -> void:
	var target: Vector3 = global_position + Vector3(0.0, CAMERA_HEIGHT, 0.0)
	_rig.global_position = _rig.global_position.lerp(target, clampf(14.0 * delta, 0.0, 1.0))
	_rig.rotation = Vector3(0.0, yaw, 0.0)
	_pitch_node.rotation = Vector3(pitch, 0.0, 0.0)
	_update_shoulder(delta)


## 這個時候想要的過肩偏移（還沒扣掉牆）：探索 0.85 m，戰鬥中或鎖定時 1.05 m。
func shoulder_target() -> float:
	return SHOULDER_OFFSET_COMBAT if lock_target != null or in_combat() else SHOULDER_OFFSET


## 目前的過肩偏移（m，SpringArm 的 x）。
func shoulder_offset() -> float:
	return _shoulder


## 跟著想要的值慢慢變；任何時候都不超過肩膀那條射線量到的空間（貼牆時立即收回）。
func _update_shoulder(delta: float) -> void:
	var want: float = shoulder_target()
	var room: float = shoulder_room(want)
	_shoulder = minf(move_toward(_shoulder, want, SHOULDER_EASE * delta), room)
	_arm.position.x = _shoulder


func _on_node_added_for_camera(n: Node) -> void:
	_exclude_from_camera(n)


## 角色（CharacterBody3D／RigidBody3D）不讓鏡頭的 SpringArm 撞到：站在諾恩身後時鏡頭不會被拉到他後腦。
func _exclude_from_camera(n: Node) -> void:
	if n == self or _arm == null:
		return
	if n is CharacterBody3D or n is RigidBody3D:
		_arm.add_excluded_object((n as CollisionObject3D).get_rid())


## 從鏡頭架（諾恩頭部高度）往右打一條射線，回傳往右最多能放多遠（m）。
## 只算場景（牆、房子、箱子）；擋到席菈、敵人、車隊等角色不算——他們走過去時鏡頭不該跟著抖。
func shoulder_room(want: float) -> float:
	if not is_inside_tree():
		return want
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var from: Vector3 = _rig.global_position
	var right: Vector3 = _rig.global_basis.x.normalized()
	var to: Vector3 = from + right * (want + SHOULDER_MARGIN)
	var ex: Array[RID] = [get_rid()]
	for _i: int in 4:
		var q := PhysicsRayQueryParameters3D.create(from, to)
		q.exclude = ex
		var hit: Dictionary = space.intersect_ray(q)
		if hit.is_empty():
			return want
		var who: Object = hit.get("collider")
		if who is CharacterBody3D or who is RigidBody3D:
			ex.append(hit.get("rid") as RID)
			continue
		var d: float = from.distance_to(hit.get("position") as Vector3)
		return clampf(d - SHOULDER_MARGIN, 0.0, want)
	return want


## 傳送玩家後呼叫，鏡頭立即就位（不從舊位置滑過來）。
func snap_camera() -> void:
	_rig.global_position = global_position + Vector3(0.0, CAMERA_HEIGHT, 0.0)
	_rig.rotation = Vector3(0.0, yaw, 0.0)
	_pitch_node.rotation = Vector3(pitch, 0.0, 0.0)
	_shoulder = minf(shoulder_target(), shoulder_room(shoulder_target())) if is_inside_tree() else shoulder_target()
	_arm.position.x = _shoulder
