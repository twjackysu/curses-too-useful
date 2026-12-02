class_name EnemyBrain
extends RefCounted
## 敵人的純邏輯狀態機：追 → 前兆 → 出招 → 破綻 → 追；失衡滿了跪地；被諾恩打中會後仰（flinch）。
## 不碰場景，只吃「離目標多遠」與時間；出招那一刻回傳 true，由角色節點判定命中。
## 數值來自 CombatTuning（<prefix>.*、difficulty.*.telegraph）。
## 一般敵人只有一招（attack_range 內就出）；精英敵人在 <prefix>.moves 定義多招，依 <prefix>.pattern 輪流，
## 每招有自己的距離（min_range～range）、前兆、出招、破綻時間（魔像：重拳／震地）。
## 連段：某招有 "chain": "<下一招 id>" 時，出招結束直接進下一招的前兆（不經破綻）。現在沒有招式用，留給之後的頭目。

## FLINCH＝被諾恩打中往後仰的那一下；RETURN＝追得離家太遠、走回家（D-303；路上挨打會轉回來，provoke，D-319）。加在最後面：前面幾個的數值不變。
enum State { IDLE, CHASE, TELEGRAPH, STRIKE, RECOVER, STAGGERED, DEAD, FLINCH, RETURN }

## 跪下的那一刻（失衡滿了、撞牆）：角色節點播「膝蓋落地」的重音。已經跪著再被逼跪不算。
signal knelt

## 被打中、往後仰的那一刻（角色節點往後退一小步）。interrupted＝這一下把正在擺的前兆打斷了。
signal flinched(interrupted: bool)

## 進入硬撐的那一刻（後仰滿 brace_after 次的那一下）：角色節點整個人變紅、播警告音。
signal braced

## 走回到家了（角色節點把生命補滿）
signal returned

const STATE_NAMES: PackedStringArray = ["idle", "chase", "telegraph", "strike", "recover", "staggered", "dead", "flinch", "return"]
## 走回家：離家多近算到了（公尺）
const HOME_REACHED: float = 1.0
## 會回家的敵人挨打（provoke）：轉回來追，這麼多秒內不管離家多遠都不回去（每挨一下重算）。
## 以前走回家的路上被砍不會回頭、到家照樣補滿——可以一路追著砍回家（D-319）
const PROVOKED_SEC: float = 6.0
## 剛走回到家：這麼多秒內人要走到 aggro_range 的這麼多成以內才會再追出去
## （不然人站在 14 m 外，牠追出去、拖太遠回家、到家又馬上追出去，一直來回）
const CALM_SEC: float = 4.0
const CALM_AGGRO: float = 0.5

var state: State = State.IDLE
var time_in_state: float = 0.0
var stagger: float = 0.0

var aggro_range: float = 14.0
var attack_range: float = 1.8
var telegraph_sec: float = 0.8
var strike_sec: float = 0.15
var recover_sec: float = 0.6
var stagger_max: float = 60.0
var stagger_kneel_sec: float = 2.0
## 前兆中受擊：不打斷出招，失衡打折（硬撐）；破綻中受擊：失衡加倍（教玩家等破綻）
var telegraph_stagger_mult: float = 0.5
var recover_stagger_mult: float = 2.0
## 目前（或下一個）招式 id（多招的敵人照這個決定出哪一招的動作與判定）
var move_id: String = "strike"
## 多招敵人：id → {telegraph, active, recover, min_range, range, ...}；空的＝一般敵人單招
var moves: Dictionary = {}
var pattern: PackedStringArray = []
## 挨打後仰。flinch_sec＝仰多久（0＝這種敵人不會後仰：樹人、頭目）。
## 後仰過 brace_after 次之後「硬撐」：不再後仰、前兆打不斷（還是會扣血），下一招一定打得出來——
## 不然一直按出手就能把人鎖到死。出完一招（進破綻）或跪完起來就重新算。招式資料寫 "unstoppable": true＝這一招永遠打不斷。
var flinch_sec: float = 0.0
var brace_after: int = 2
## 硬撐中挨打只扣幾成（1＝照扣）。沒有這個的話，諾恩一下 24 點、前兆 0.75 秒裡還能再打兩下——
## 他變紅之後那一招還沒打出來人就倒了，「變紅 → 閃」等於不存在，一直按就贏。
var brace_armor: float = 1.0
## 後仰的時候被往後推多遠（公尺；角色節點在 flinch_sec 內走完）
var flinch_push: float = 0.4
## 這一輪已經後仰了幾次（出完一招歸零）；畫面（硬撐的顏色）與測試用 is_braced()
var interrupts: int = 0
## 這一幀可不可以開始擺前兆（角色節點每幀設：同時只有幾個人可以對同一個目標出手）
var may_attack: bool = true
## 追人時離家（生出來的地方）超過這麼遠就放棄、走回家（公尺；0＝不回家：教學戰的史萊姆、Boss）。數值在 <prefix>.leash
var leash: float = 0.0
## 現在離家多遠（角色節點每幀設）
var home_dist: float = 0.0
var _pattern_i: int = 0
var _telegraph_mult: float = 1.0
var _base_telegraph: float = 0.8
var _base_recover: float = 0.6
## 這次跪地要多久（撞牆等特殊跪地會改）
var _kneel_sec: float = 2.0
## 挨打之後還有幾秒不回家（provoke）、剛到家還有幾秒不容易再追出去
var _provoked: float = 0.0
var _calm: float = 0.0


func configure(prefix: String, difficulty: String = "standard") -> EnemyBrain:
	_telegraph_mult = CombatTuning.num("difficulty.%s.telegraph" % difficulty, 1.0)
	_base_telegraph = CombatTuning.num(prefix + ".telegraph", 0.8)
	telegraph_sec = _base_telegraph * _telegraph_mult
	stagger_max = CombatTuning.num(prefix + ".stagger_max", 60.0)
	stagger_kneel_sec = CombatTuning.num(prefix + ".stagger_kneel", 2.0)
	_base_recover = CombatTuning.num(prefix + ".recover", 0.6)
	recover_sec = _base_recover
	attack_range = CombatTuning.num(prefix + ".attack_range", 1.8)
	telegraph_stagger_mult = CombatTuning.num(prefix + ".telegraph_stagger_mult", 0.5)
	recover_stagger_mult = CombatTuning.num(prefix + ".recover_stagger_mult", 2.0)
	# 後仰的幾個數字只有會後仰的敵人才寫；沒寫＝不後仰，不要印「沒有這個 key」
	flinch_sec = CombatTuning.num(prefix + ".flinch", 0.0) if _has(prefix + ".flinch") else 0.0
	leash = CombatTuning.num(prefix + ".leash", 0.0) if _has(prefix + ".leash") else 0.0
	brace_after = int(CombatTuning.num(prefix + ".brace_after", 2.0)) if _has(prefix + ".brace_after") else 2
	flinch_push = CombatTuning.num(prefix + ".flinch_push", 0.4) if _has(prefix + ".flinch_push") else 0.4
	brace_armor = CombatTuning.num(prefix + ".brace_armor", 1.0) if _has(prefix + ".brace_armor") else 1.0
	var mv: Variant = CombatTuning.value(prefix + ".moves", {}) if _has(prefix + ".moves") else {}
	# 複製一份：個別敵人改自己的招式數值時，不能改到共用的 CombatTuning 資料
	moves = (mv as Dictionary).duplicate(true) if mv is Dictionary else {}
	var pat: Variant = CombatTuning.value(prefix + ".pattern", []) if _has(prefix + ".pattern") else []
	pattern = PackedStringArray(pat as Array) if pat is Array else PackedStringArray()
	if not moves.is_empty() and pattern.is_empty():
		pattern = PackedStringArray(moves.keys())
	if not pattern.is_empty():
		move_id = pattern[0]
	return self


func state_name() -> String:
	return STATE_NAMES[state]


## 某招的數值（沒有就回傳 fallback）。
func move_num(id: String, key: String, fallback: float = 0.0) -> float:
	var m: Variant = moves.get(id, {})
	if m is Dictionary and (m as Dictionary).has(key):
		return float((m as Dictionary)[key])
	return fallback


## 每幀呼叫。回傳 true＝這一幀出招（角色節點去判定命中）。
func tick(delta: float, dist_to_target: float) -> bool:
	time_in_state += delta
	_provoked = maxf(_provoked - delta, 0.0)
	_calm = maxf(_calm - delta, 0.0)
	match state:
		State.IDLE:
			if dist_to_target <= aggro_range * (CALM_AGGRO if _calm > 0.0 else 1.0):
				_enter(State.CHASE)
		State.CHASE:
			if leash > 0.0 and home_dist > leash and _provoked <= 0.0:
				_enter(State.RETURN)
			elif may_attack and _choose_move(dist_to_target):
				_enter(State.TELEGRAPH)
		State.RETURN:
			if home_dist <= HOME_REACHED:
				stagger = 0.0
				interrupts = 0
				_calm = CALM_SEC
				_enter(State.IDLE)
				returned.emit()
		State.TELEGRAPH:
			if time_in_state >= telegraph_sec:
				_enter(State.STRIKE)
				return true
		State.STRIKE:
			if time_in_state >= strike_sec:
				var nxt: String = _chain_of(move_id)
				if nxt != "":
					_set_move(nxt)
					_enter(State.TELEGRAPH)
				else:
					interrupts = 0
					_enter(State.RECOVER)
		State.FLINCH:
			if time_in_state >= flinch_sec:
				_enter(State.CHASE)
		State.RECOVER:
			if time_in_state >= recover_sec:
				_enter(State.CHASE)
		State.STAGGERED:
			if time_in_state >= _kneel_sec:
				stagger = 0.0
				interrupts = 0
				_enter(State.CHASE)
	return false


## 依距離挑下一招；挑到就設定這招的時間並回傳 true。
func _choose_move(dist: float) -> bool:
	if moves.is_empty():
		if dist > attack_range:
			return false
		telegraph_sec = _base_telegraph * _telegraph_mult
		recover_sec = _base_recover
		return true
	for k: int in pattern.size():
		var i: int = (_pattern_i + k) % pattern.size()
		var id: String = pattern[i]
		var too_close: bool = dist < move_num(id, "min_range", 0.0)
		if not too_close and dist <= move_num(id, "range", attack_range):
			_pattern_i = (i + 1) % pattern.size()
			_set_move(id)
			return true
	return false


func _set_move(id: String) -> void:
	move_id = id
	telegraph_sec = move_num(id, "telegraph", _base_telegraph) * _telegraph_mult
	strike_sec = move_num(id, "active", 0.15)
	recover_sec = move_num(id, "recover", _base_recover)


func _chain_of(id: String) -> String:
	var m: Variant = moves.get(id, {})
	return str((m as Dictionary).get("chain", "")) if m is Dictionary else ""


## 這一次跪地要跪多久（失衡滿了＝stagger_kneel、力竭之類的特殊跪地另外給）
func kneel_sec() -> float:
	return _kneel_sec


## 前兆進度 0..1（敵人身上的綠光越來越亮、怪物舉到多高）。
func telegraph_progress() -> float:
	return clampf(time_in_state / telegraph_sec, 0.0, 1.0) if state == State.TELEGRAPH else 0.0


## 受到失衡值（依狀態套倍率）；滿了打斷前兆並跪地。回傳是否因此跪地。
func add_stagger(amount: float) -> bool:
	if state == State.DEAD or state == State.STAGGERED:
		return false
	stagger += amount * stagger_mult()
	if stagger >= stagger_max:
		_kneel_sec = stagger_kneel_sec
		_enter(State.STAGGERED)
		return true
	return false


## 被諾恩打中的那一下：往後仰 flinch_sec 秒。追人中 → 停一下；前兆中 → 打斷（標了打不斷的招除外）。
## 出招、破綻、跪地中不改狀態（破綻的時間不會被重新算，不然打得越快他越晚醒）。
## 每後仰一次記一次；記滿 brace_after 次就「硬撐」：不再後仰，直到他打出一招。回傳有沒有真的後仰。
func flinch() -> bool:
	if flinch_sec <= 0.0 or is_braced():
		return false
	var interrupted: bool = state == State.TELEGRAPH
	if interrupted and _unstoppable(move_id):
		return false
	if state not in [State.CHASE, State.FLINCH, State.TELEGRAPH]:
		return false
	interrupts += 1
	_enter(State.FLINCH)
	flinched.emit(interrupted)
	if is_braced():
		braced.emit()
	return true


## 挨打（會回家的敵人才有作用：leash > 0）。待機中 → 追；走回家的路上 → 轉回來追；
## 之後 PROVOKED_SEC 秒內不管離家多遠都不回家（一直打就一直追；人跑掉不打了，過幾秒照樣回家補滿）。
## 回傳有沒有因此轉回來（從待機或走回家變成追）。
func provoke() -> bool:
	if leash <= 0.0 or state == State.DEAD:
		return false
	_provoked = PROVOKED_SEC
	_calm = 0.0
	if state == State.IDLE or state == State.RETURN:
		_enter(State.CHASE)
		return true
	return false


## 還在「挨打之後不回家」的那幾秒裡（測試、畫面用）
func is_provoked() -> bool:
	return _provoked > 0.0


## 手上的事停下來、回到追人（丟毒瓶的愣住）：追人／後仰／前兆中才有作用；出招、破綻、跪地、倒下不動。
## 回傳有沒有真的取消了一個前兆。
func break_off() -> bool:
	if state not in [State.CHASE, State.TELEGRAPH, State.FLINCH]:
		return false
	var was_windup: bool = state == State.TELEGRAPH
	_enter(State.CHASE)
	return was_windup


## 硬撐中：打不斷、不後仰（已經後仰過 brace_after 次），打出一招之後才重新算。
func is_braced() -> bool:
	return flinch_sec > 0.0 and interrupts >= brace_after and state != State.DEAD


## 這一刻挨打扣幾成：硬撐、而且那一招還沒打完（追人／後仰／前兆／出招）＝brace_armor；進了破綻或跪下就照扣。
func armor_mult() -> float:
	if is_braced() and state in [State.CHASE, State.FLINCH, State.TELEGRAPH, State.STRIKE]:
		return brace_armor
	return 1.0


func _unstoppable(id: String) -> bool:
	var m: Variant = moves.get(id, {})
	return m is Dictionary and bool((m as Dictionary).get("unstoppable", false))


## 衝撞撞牆之類的硬直：直接跪地 seconds 秒（不累積失衡）。
func force_kneel(seconds: float) -> void:
	if state == State.DEAD:
		return
	_kneel_sec = seconds
	_enter(State.STAGGERED)


## 目前狀態下受擊的失衡倍率。
func stagger_mult() -> float:
	match state:
		State.TELEGRAPH:
			return telegraph_stagger_mult
		State.RECOVER:
			return recover_stagger_mult
	return 1.0


## 正在出的招（前兆／出招中），沒有就回傳空字串。
func current_move() -> String:
	return move_id if state in [State.TELEGRAPH, State.STRIKE] else ""


## 破綻中（攻擊後或跪地）。
func is_open() -> bool:
	return state == State.RECOVER or state == State.STAGGERED


func kill() -> void:
	_enter(State.DEAD)


## 在走路（追人、走回家）
func is_moving() -> bool:
	return state == State.CHASE or state == State.RETURN


func _enter(s: State) -> void:
	var was: State = state
	state = s
	time_in_state = 0.0
	if s == State.STAGGERED and was != State.STAGGERED:
		knelt.emit()


static func _has(path: String) -> bool:
	var node: Variant = CombatTuning.value(path.get_slice(".", 0), {})
	return node is Dictionary and (node as Dictionary).has(path.get_slice(".", 1))
