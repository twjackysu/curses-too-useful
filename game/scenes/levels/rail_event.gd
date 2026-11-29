class_name RailEvent
extends Node
## 森林裡的斷軌事件（docs/story/chapter-1-expanded.md「自由時段 B｜森林裡那台沒煞車的車」；第一章 ⑥）的劇情。
## 看得到的東西在 RailSite、規則在 RailRescue（純邏輯）。CorruptForest 生出它。
## 流程：岔路口聽到有人在數數 → 木軌盡頭的阿展（對話 ch1_rail_azhan）→ 伸手搆拉桿差半步、席菈放一朵毒蕈試車 → 兩條走法：
##   坡頂放繩：夠快地砍開纏住絞盤的三股藤（踩網吃麻痺；帶暖泥塞省一股）→ 搖絞盤
##   坡底接車：樹人在枯木旁砸地把它震倒（樹人倒了自己砍；帶鐵盾可以架在窄軌上）→ 踩上去頂住車頭
## → 最後一下照跟席菈的約定（ch1.after_slimes_answer：warn_me＝她舉弩等玩家給信號、medicine＝她喊「低頭」自己射）打開車扣，
##   被車扣壓著的煞車繩甩下來、阿展用左手把它拉到底 → 車停回主軌、對話 ch1_rail_saved（兩種金光；最後一句設 ch1.cart_saved）。
## 講過話、車還沒救下來的時候可以再問阿展一次（照做到哪一步提醒下一步）。
## 任務 gather 階段要「蕈採滿且車停穩」才聽到慘叫（data/quests/ch1_main.json）。
## 劇情旗標：ch1.rail_heard、ch1.azhan_met（對話設）、ch1.cart_tried、ch1.rail_rope、ch1.rail_ramp（"tree"／"shield"）、
## ch1.cart_route（"top"／"bottom"：最後那一下演完了）、ch1.cart_saved（對話設）。

const FLAG_MET: String = "ch1.azhan_met"
const FLAG_TRIED: String = "ch1.cart_tried"
const FLAG_ROPE: String = "ch1.rail_rope"
const FLAG_RAMP: String = "ch1.rail_ramp"
const FLAG_ROUTE: String = "ch1.cart_route"
const FLAG_SAVED: String = "ch1.cart_saved"
## 阿展把杯架拆下來、把五朵毒蕈一份一份裝好了（蕈採滿且車停穩之後；任務 gather 階段要這個才聽到慘叫）
const FLAG_PACKED: String = "ch1.cart_packed"
const FLAG_PROMISE: String = "ch1.after_slimes_answer"
## 坡底接車失手：車翻進棧橋底下的泥灘了（還沒扳回來）
const FLAG_MIRED: String = "ch1.cart_mired"
const MEET_DIALOGUE: String = "ch1_rail_azhan"
const SAVED_DIALOGUE: String = "ch1_rail_saved"
const AZHAN_KEY: String = "SPK_AZHAN"
const CART_KEY: String = "RAIL_CART"
const PLUG_ITEM: String = "warm_mud_plug"
const SHIELD_ITEM: String = "rusty_shield"
## 走到岔路口（陷阱林）這麼近就聽到數數；走到離阿展這麼近他數出聲
const HEAR_DIST: float = 9.0
const COUNT_DIST: float = 15.0
## 頂住車頭的那一下從哪裡踩上去（倒下去的枯木腳下：樹樁旁邊）
const TREE_FOOT: Vector3 = Vector3(54.0, 0.0, -47.0)
## 坡底：踩著枯木（或架在斷軌上的盾）走上橋面的速度（腳步照這個播）、走到車頭之後停多久才開始瞄
const CLIMB_SPEED: float = 1.7
const CLIMB_SETTLE: float = 0.45
## 走上去那一段的鏡頭：枯木從北邊看（泥灘那一邊）；盾從南邊看（跟伸手那一下差不多）
const CLIMB_EYE: Vector3 = Vector3(49.6, 2.5, -50.2)
const CLIMB_AIM: Vector3 = Vector3(53.0, 1.1, -45.0)
## 最後那一下的時間軸（秒）：畫面暗一下擺好位置（坡底：諾恩弓著身頂住車頭；坡頂：從坡頂的鏡頭看他搖絞盤 CRANK_SHOT_SEC 秒、
## 繩放一段、車往下放 CRANK_LOWER 公尺）→ 從阿展這一邊看：席菈舉弩瞄著車扣（等信號／喊低頭之後 DUCK_SEC 秒）→ 藥瓶飛 VIAL_SEC 秒打上車扣
## → 車扣彈開、車往下滑一小步（LURCH：坡底頂著／坡頂繩拉著），煞車繩 CORD_FLY_SEC 秒甩到阿展手上，他 PULL_AT 秒後用左手往下拉
## （拉到一半 HAUL_AT 拉桿倒到底）→ 一共 BRAKE_SEC 秒 → 畫面再暗一下，車停回主軌
const DIM: Vector3 = Vector3(0.3, 0.2, 0.35)
const CRANK_SHOT_SEC: float = 2.4
const CRANK_LOWER: float = 0.3
const DUCK_SEC: float = 0.8
const VIAL_SEC: float = 0.42
const VIAL_ARC: float = 0.4
const LURCH: Vector2 = Vector2(0.28, 0.12)
const CORD_FLY_SEC: float = 0.5
const PULL_AT: float = 0.1
const HAUL_AT: float = 0.75
const BRAKE_SEC: float = 2.3
## 煞車拉住之後車怎麼回到主軌（以前畫面暗一下就擺好）：阿展把拉桿放鬆一半（LEVER_EASE）、退到 AZHAN_EASE（繩還在他手上）——
##   坡頂：諾恩接著搖絞盤，繩把車一路放下棧橋、順著垂下來的斷軌放到主軌上（LOWER_SEC 秒），阿展拉到底；畫面暗一下諾恩從坡頂下來
##   坡底：諾恩從橋面跳下來（HOP_SEC 秒，落在 HOP_TO），車自己滑下棧橋（SLIP_SEC 秒）、車頭插進斷口底下的軟泥停住，停 MIRED_SEC 秒，
##     兩人走到車尾（PUSH_OFFSET_*）把它推出軟泥（PUSH_SEC 秒，推到 PUSH_TO_X），之後它自己滑回主軌（ROLL_SEC 秒），阿展拉到底
const LEVER_EASE: float = 0.72
const AZHAN_EASE: Vector3 = Vector3(49.0, 0.0, -41.75)
const LOWER_SEC: float = 3.4
const HOP_SEC: float = 0.45
const HOP_TO: Vector3 = Vector3(51.6, 0.0, -44.5)
const SLIP_SEC: float = 1.3
const MIRED_SEC: float = 1.1
const PUSH_OFFSET_N: Vector3 = Vector3(1.2, 0.0, -0.7)
const PUSH_OFFSET_S: Vector3 = Vector3(1.2, 0.0, 0.7)
const PUSH_SEC: float = 1.2
const PUSH_TO_X: float = 49.4
const ROLL_SEC: float = 1.5
const MUD_BITS: Color = Color(0.22, 0.14, 0.08)
## 坡底：車扣彈開、車往下衝的那一下要在 BRACE_WINDOW 秒內按互動頂住（畫面下方有提示；頂住之後阿展才拉得住煞車）。
## 沒頂住＝接車失手（劇本「接車失手會卡進下方泥灘，能繞下去扳回來」）：車把諾恩撞下橋面（落在 KNOCK_TO）、翻出棧橋北邊的邊，
## WRECK_SEC 秒滑進底下的泥灘（RailSite.WRECK_SPOT），FAIL_SEC 秒後放開；走到車旁按互動，兩人把它扳起來（PRY_SEC 秒），
## 畫面暗一下推回主軌，阿展用左手拉煞車（PULL_HOME_SEC 秒）→ 救完車那段話
const BRACE_WINDOW: float = 1.3
const BRACE_CREEP: float = 0.18
const KNOCK_TO: Vector3 = Vector3(52.3, 0.0, -45.4)
const WRECK_SEC: float = 0.9
const FAIL_SEC: float = 2.4
const PRY_SEC: float = 1.4
const PULL_HOME_SEC: float = 1.6
## 席菈舉著弩等的時候停在 shoot 動作的第幾秒（舉到定位之後、擊發之前）
const AIM_HOLD: float = 0.5
## 伸手搆繩的那一下：南邊的鏡頭停多久、席菈退到哪裡看
const REACH_SHOT_SEC: float = 2.2
const REACH_SERA: Vector3 = Vector3(48.6, 0.0, -43.9)
## 裝藥材那一段：籃子擺哪、阿展站哪（車的南邊）、鏡頭；一個杯架隔多久、整段多久
const PACK_CRATE: Vector3 = Vector3(45.55, 0.0, -41.95)
const PACK_STAND: Vector3 = Vector3(46.85, 0.0, -42.15)
const PACK_EYE: Vector3 = Vector3(43.4, 1.9, -39.3)
const PACK_AIM: Vector3 = Vector3(46.4, 0.7, -42.5)
const PACK_FIRST: float = 0.5
const PACK_STEP: float = 0.55
const PACK_FLY: float = 0.35
const PACK_SEC: float = 4.6
const PACK_GLOW: Color = Color(0.45, 0.95, 1.0)
## 救完車之後走到這麼近，他轉過來看著人
const AZHAN_LOOK_DIST: float = 6.0
## 等信號最多等這麼久（玩家沒按也會繼續：不卡住）
const SIGNAL_MAX: float = 12.0
## 藤長回來的時候席菈提醒去踩網：隔這麼久才再喊一次
const VINE_BARK_EVERY: float = 9.0
## 砍斷的藤飛出來的碎葉、車扣彈開的火星
const VINE_BITS: Color = Color(0.32, 0.66, 0.28)
const BUCKLE_GOLD: Color = Color(1.0, 0.8, 0.3)

var level: StoryLevel
var player: PlayerController
var hud: Hud
var sera: Sera
var explore: ForestExplore
var site: RailSite
var rescue := RailRescue.new()
var azhan: Npc
var azhan_use: Interactable
var reach_use: Interactable
var vine_knot: Choppable
var winch_use: Interactable
var tree_chop: Choppable
var shield_use: Interactable
var hold_use: Interactable
var weigh_use: Interactable
var pry_use: Interactable
## 正在演裝藥材的那一段
var packing: bool = false
## 最後那一下的鏡頭（等信號、藥瓶飛、阿展拉煞車都從阿展這一邊看；畫面暗下去停車的時候收掉）
var final_camera: FinisherCamera
## 最後那一下演到哪：0＝沒在演、1＝暗下去擺位置、2＝席菈舉弩（等信號或等低頭）、3＝藥瓶在飛、4＝阿展拉煞車、
## 5＝車往下走（坡頂繩放下來／坡底滑下來插進軟泥）、6＝坡底兩人把車推出軟泥、車滑回主軌／坡頂畫面暗一下諾恩下來
var final_step: int = 0
## 坡底：走上橋面還要經過的點（走完就頂住車頭）、走完之後過了多久
var _climb: Array[Vector3] = []
var _climb_done_t: float = -1.0
## 坡底：車扣彈開之後頂住了沒、在第幾秒頂住的
var _braced: bool = false
var _braced_at: float = 0.0
## 坡底：車插進軟泥了沒、開始推了沒
var _mired: bool = false
var _pushing: bool = false
var final_route: String = ""
var _final_t: float = 0.0
## 這一次最後一下：阿展開始拉了嗎、拉到底了嗎
var _pulling: bool = false
var _hauled: bool = false
## 模型不在的時候搖把照時間轉（有模型就照 crank 動作播到哪）
var _crank_t: float = 0.0
## 等信號最多等多久（平常 SIGNAL_MAX；連拍用的開發旗標縮短）
var _signal_max: float = SIGNAL_MAX
## 連拍用：坡底車扣一開就自己頂住（沒有人按鍵）
var _auto_brace: bool = false
## 連拍用（`--rail=miss-bottom`）：接車失手的那一刻才開始連拍
var _burst_on_fail: bool = false
var _tree_hinted: bool = false
var _vine_bark_in: float = 0.0
## 最後那一下演的時候先停住的敵人（演完放開）
var _paused_foes: Array[Node] = []


static func create(p_level: StoryLevel, p_player: PlayerController, p_hud: Hud, p_sera: Sera, p_explore: ForestExplore) -> RailEvent:
	var e := RailEvent.new()
	e.name = "RailEvent"
	e.level = p_level
	e.player = p_player
	e.hud = p_hud
	e.sera = p_sera
	e.explore = p_explore
	return e


func _ready() -> void:
	add_to_group(Interactable.GROUP)
	site = RailSite.new()
	level.add_child(site)
	var st: GameState = Game.session.state
	# 面向西邊（玩家走過來的方向；車在他背後——他在數身邊木箱裡的杯子）
	azhan = Npc.create("Azhan", "azhan", RailSite.AZHAN_SEAT, 90.0)
	azhan.doll_colors(Color(0.5, 0.42, 0.3), Color(0.3, 0.42, 0.36))
	azhan.pose = "sit"
	level.add_child(azhan)
	azhan_use = _use("AzhanTalk", RailSite.AZHAN_SEAT, "HINT_TALK_AZHAN", 2.6, _on_azhan_used)
	reach_use = _use("CartReach", RailSite.REACH_SPOT, "HINT_RAIL_REACH", 2.0, _on_reach_used)
	winch_use = _use("WinchCrank", RailSite.WINCH + Vector3(0, 0, 1.0), "HINT_RAIL_WINCH", 2.4, func(_by: PlayerController) -> void: start_final("top"))
	shield_use = _use("ShieldPlace", RailSite.REACH_SPOT + Vector3(0, 0, 0.9), "HINT_RAIL_SHIELD", 2.2, _on_shield_used)
	hold_use = _use("CartHold", TREE_FOOT, "HINT_RAIL_HOLD", 2.4, func(_by: PlayerController) -> void: start_final("bottom"))
	weigh_use = _use("CartWeigh", RailSite.WEIGH_SPOT, "HINT_RAIL_WEIGH", 1.8, _on_weigh_used)
	pry_use = _use("CartPry", RailSite.WRECK_SPOT, "HINT_RAIL_PRY", 2.4, func(_by: PlayerController) -> void: _start_pry())
	vine_knot = Choppable.create("VineKnot", RailSite.WINCH)
	vine_knot.chopped.connect(_on_vine_chopped)
	level.add_child(vine_knot)
	tree_chop = Choppable.create("DeadTreeChop", RailSite.DEAD_TREE)
	tree_chop.chopped.connect(_on_tree_chopped)
	level.add_child(tree_chop)
	# 讀檔：照旗標擺回去
	rescue.rope_free = bool(st.get_flag(FLAG_ROPE, false))
	rescue.ramp = str(st.get_flag(FLAG_RAMP, ""))
	if rescue.ramp == "tree":
		site.topple(false)
	elif rescue.ramp == "shield":
		site.place_shield()
	site.show_vines(RailRescue.VINES if rescue.rope_free else 0)
	site.show_rope_free(rescue.rope_free)
	if str(st.get_flag(FLAG_ROUTE, "")) != "":
		_settle()
	elif _flag(FLAG_MIRED):
		site.wreck_cart(0.0)
	for v: Variant in (explore.packs.get("rail_mud", []) as Array):
		if v is SporeTreant:
			(v as SporeTreant).slammed.connect(_on_treant_slam)
	if level is CorruptForest:
		var cam: TalkCamera = (level as CorruptForest).talk_camera
		cam.cast[AZHAN_KEY] = azhan
		cam.cast[CART_KEY] = site.cart
	Game.dialogue_ended.connect(_on_dialogue_ended)
	# 截圖／連拍用（配 `--explore --at=…`）：`--rail=met` 跟阿展講過了、`--rail=tried` 兩條走法開放了、`--rail=rope`／`--rail=tree`／
	# `--rail=shield` 那一條準備好了、`--rail=final-top`／`--rail=final-bottom` 進場 1.5 秒後演最後那一下、`--rail=saved` 車停穩了；
	# `--rail=cut` 進場 1.5 秒後連砍三股藤（繩落下來）、`--rail=fell` 枯木被震倒——都從那一刻開始連拍；
	# `--rail=final-top-signal`／`final-bottom-signal` 是等信號的版本
	var demo: String = str(Game.level_args().get("rail", ""))
	if demo != "":
		_demo(demo)


func _demo(demo: String) -> void:
	if demo == "talk":
		# `--rail=talk`：進場就開始阿展那段話（配 `--talk-skip=N`）
		get_tree().create_timer(0.3).timeout.connect(func() -> void: Game.start_dialogue(MEET_DIALOGUE))
		return
	Game.session.set_flag(FLAG_MET, true)
	if demo == "met":
		return
	if demo == "reach":
		# `--rail=reach`：進場 1.5 秒後伸手搆繩（從那一刻開始連拍）
		get_tree().create_timer(1.5).timeout.connect(func() -> void:
			App.burst_start_in(1)
			_on_reach_used(player))
		return
	Game.session.set_flag(FLAG_TRIED, true)
	if demo in ["rope", "final-top", "final-top-signal", "descent-top"]:
		rescue.rope_free = true
		Game.session.set_flag(FLAG_ROPE, true)
		site.show_vines(RailRescue.VINES)
		site.show_rope_free(true)
	if demo in ["tree", "final-bottom", "final-bottom-signal", "descent-bottom", "miss-bottom"]:
		rescue.ramp = "tree"
		Game.session.set_flag(FLAG_RAMP, "tree")
		site.topple(false)
	if demo == "shield":
		rescue.ramp = "shield"
		Game.session.set_flag(FLAG_RAMP, "shield")
		site.place_shield()
	if demo.begins_with("final-") or demo == "miss-bottom":
		# `--rail=miss-bottom`：坡底沒有人頂住（接車失手）；其他的坡底版本車扣一開就自己頂住
		_auto_brace = demo != "miss-bottom"
		_burst_on_fail = demo == "miss-bottom"
		var route: String = demo.trim_prefix("final-") if demo != "miss-bottom" else "bottom"
		if route.ends_with("-signal"):
			# `--rail=final-bottom-signal`：說好「先說一聲」的版本（她舉著弩等信號）；沒有人按，等 2.5 秒就當作給了
			route = route.trim_suffix("-signal")
			Game.session.set_flag(FLAG_PROMISE, "warn_me")
			_signal_max = 2.5
		get_tree().create_timer(1.5).timeout.connect(func() -> void:
			if not _burst_on_fail:
				App.burst_start_in(1)
			start_final(route))
	if demo == "wreck" or demo == "pry":
		# `--rail=wreck`：車已經翻進泥灘（接車失手之後）；`--rail=pry`：再過 1.5 秒開始扳車（從那一刻開始連拍）
		rescue.ramp = "tree"
		Game.session.set_flag(FLAG_RAMP, "tree")
		site.topple(false)
		Game.session.set_flag(FLAG_MIRED, true)
		site.wreck_cart(0.0)
		if demo == "pry":
			get_tree().create_timer(1.5).timeout.connect(func() -> void:
				App.burst_start_in(1)
				_start_pry())
	if demo.begins_with("descent-"):
		# `--rail=descent-top`／`descent-bottom`：進場 1.5 秒後直接從煞車拉住的那一刻開始（車往下放／滑下來、坡底推出軟泥），開始連拍
		get_tree().create_timer(1.5).timeout.connect(func() -> void:
			App.burst_start_in(1)
			_jump_to_descent(demo.trim_prefix("descent-")))
	if demo == "cut":
		for i: int in RailRescue.VINES:
			get_tree().create_timer(1.5 + 0.25 * float(i)).timeout.connect(func() -> void:
				if i == 0:
					App.burst_start_in(1)
				_on_vine_chopped({}))
	if demo == "fell":
		get_tree().create_timer(1.5).timeout.connect(func() -> void:
			App.burst_start_in(1)
			_tree_down(true))
	if demo == "saved":
		Game.session.set_flag(FLAG_ROUTE, "top")
		Game.session.set_flag(FLAG_SAVED, true)
		_settle()
	if demo == "saved-talk" or demo == "pack":
		# `--rail=saved-talk`：車停穩了、進場就開始救完車那段話（配 `--talk-skip=N`）；`--rail=pack`：蕈也採滿了，
		# 進場 1.5 秒後阿展裝藥材（從那一刻開始連拍）
		Game.session.set_flag(FLAG_ROUTE, "top")
		_settle()
		if demo == "pack":
			Game.session.set_flag(ForestExplore.FLAG_MUSHROOMS, ForestExplore.MUSHROOM_NEED)
			Game.session.set_flag(FLAG_SAVED, true)
			get_tree().create_timer(1.5).timeout.connect(func() -> void:
				App.burst_start_in(1)
				start_pack())
		else:
			get_tree().create_timer(0.3).timeout.connect(func() -> void:
				App.burst_start_in(1)
				Game.start_dialogue(SAVED_DIALOGUE))


func _use(node_name: String, at: Vector3, hint: String, reach: float, on_used: Callable) -> Interactable:
	var it: Interactable = Interactable.create(node_name, at, hint, reach)
	it.enabled = false
	it.used.connect(on_used)
	level.add_child(it)
	return it


func _flag(key: String) -> bool:
	return bool(Game.session.state.get_flag(key, false))


func is_saved() -> bool:
	return _flag(FLAG_SAVED)


## 最後那一下演完了（車停回主軌；對話可能還沒講）
func is_settled() -> bool:
	return str(Game.session.state.get_flag(FLAG_ROUTE, "")) != ""


func _physics_process(delta: float) -> void:
	if not Game.session.in_story():
		return
	var st: GameState = Game.session.state
	var open: bool = ForestExplore.unlocked(st)
	var met: bool = _flag(FLAG_MET)
	var tried: bool = _flag(FLAG_TRIED)
	var settled: bool = is_settled()
	var busy: bool = final_step != 0 or packing
	var mired: bool = _flag(FLAG_MIRED) and not settled
	var working: bool = open and tried and not settled and not busy and not mired
	pry_use.enabled = open and mired and not busy
	azhan_use.enabled = open and not busy and (not settled or is_saved())
	# 救完車：走近的時候他轉過來看著人
	if is_saved() and not busy and player.global_position.distance_to(azhan.global_position) < AZHAN_LOOK_DIST:
		azhan.face(player.global_position)
	reach_use.enabled = open and met and not tried
	vine_knot.active = working and not rescue.rope_free
	winch_use.enabled = working and rescue.rope_free
	tree_chop.active = working and rescue.ramp == ""
	shield_use.enabled = working and rescue.ramp == "" and int(st.items.get(SHIELD_ITEM, 0)) > 0
	hold_use.enabled = working and rescue.ramp != ""
	weigh_use.enabled = working and int(st.get_flag(ForestExplore.FLAG_MUSHROOMS, 0)) > 0
	hold_use.position = TREE_FOOT if rescue.ramp == "tree" else RailSite.REACH_SPOT
	rescue.has_plug = int(st.items.get(PLUG_ITEM, 0)) > 0
	if open and not met:
		var here: Vector2 = ForestMap.flat(player.global_position)
		if here.distance_to(Vector2(ForestMap.TRAPS.x, ForestMap.TRAPS.y)) < HEAR_DIST and st.grant_once("ch1.rail_heard"):
			hud.show_center_lines("CH1_RAIL_HEARD_LINE1", "CH1_RAIL_HEARD_LINE2", 6.0)
		if player.global_position.distance_to(azhan.global_position) < COUNT_DIST and st.grant_once("ch1.azhan_count_bark"):
			hud.show_bark(azhan, "BARK_AZHAN_COUNT", 3.6, AZHAN_KEY)
	_vine_bark_in = maxf(_vine_bark_in - delta, 0.0)
	if working and rescue.tick(delta):
		site.show_vines(0)
		# 自動攻擊會一直砍、一直長回來：這一句隔一陣子才再喊
		if _vine_bark_in <= 0.0 and sera.joined:
			_vine_bark_in = VINE_BARK_EVERY
			hud.show_bark(sera, "BARK_SERA_VINES_BACK", 3.4, Sera.NAME_KEY)
	if busy:
		_tick_final(delta)


# ---------------------------------------------------------------- 阿展與「先動手」

func _on_azhan_used(_by: PlayerController) -> void:
	if can_pack():
		start_pack()
	elif is_saved() and not _flag(FLAG_PACKED):
		hud.show_bark(azhan, "BARK_AZHAN_WAIT_MUSHROOMS", 3.6, AZHAN_KEY)
	elif is_saved():
		hud.show_bark(azhan, "BARK_AZHAN_AFTER", 3.6, AZHAN_KEY)
	elif _flag(FLAG_MET):
		hud.show_bark(azhan, azhan_hint(), 5.0, AZHAN_KEY)
	else:
		Game.start_dialogue(MEET_DIALOGUE)


## 講過話、車還沒救下來：再問他一次，他照現在做到哪一步提醒下一步
func azhan_hint() -> String:
	if not _flag(FLAG_TRIED):
		return "BARK_AZHAN_HINT_REACH"
	if _flag(FLAG_MIRED):
		return "BARK_AZHAN_HINT_PRY"
	if rescue.rope_free:
		return "BARK_AZHAN_HINT_WINCH"
	if rescue.ramp != "":
		return "BARK_AZHAN_HINT_HOLD"
	return "BARK_AZHAN_HINT_WAYS"


## 伸手去搆拉桿垂下來的煞車繩：站到斷口邊上、往前伸手——從南邊的鏡頭看得到手與繩頭之間還空著一段（差半步）。
## 席菈把一朵夜光毒蕈放進車架——車往下沉一寸；拿回來又浮上來。兩條走法從這裡開放
func _on_reach_used(by: PlayerController) -> void:
	Game.session.set_flag(FLAG_TRIED, true)
	# 站到斷口邊上（南邊的鏡頭停著的這幾秒是過場：玩家不能動）
	by.global_position = RailSite.REACH_STAND + Vector3(0, by.global_position.y, 0)
	by.velocity = Vector3.ZERO
	# 收劍、空手去搆（拿著劍的話劍尖就碰到繩了）
	by.sheathe(true)
	by.gesture("reach", site.tail_end())
	FinisherCamera.play_shot(level, RailSite.REACH_EYE, RailSite.REACH_AIM, REACH_SHOT_SEC, by.camera())
	if sera.joined:
		# 她退到斷口西邊看（不擋在鏡頭與斷口之間）
		sera.hold_at = REACH_SERA
		sera.hold_look = site.cart.global_position
	get_tree().create_timer(REACH_SHOT_SEC, false, true).timeout.connect(func() -> void:
		if final_step == 0:
			by.sheathe(false)
		# 這時候已經在演最後那一下（她被擺到別的地方）就不動她
		if sera.hold_at == REACH_SERA:
			sera.hold_at = Vector3.INF
			sera.hold_look = Vector3.INF)
	hud.show_banner("CH1_RAIL_SHORT", 2.4)
	get_tree().create_timer(1.3, false, true).timeout.connect(func() -> void:
		if sera.joined:
			hud.show_bark(sera, "BARK_SERA_RAIL_MUSHROOM", 4.2, Sera.NAME_KEY)
		_dip_cart())
	get_tree().create_timer(4.6, false, true).timeout.connect(func() -> void:
		hud.show_center_lines("CH1_RAIL_WAYS_LINE1", "CH1_RAIL_WAYS_LINE2", 8.0, Hud.CENTER_LINE2_COLOR))
	Game.session.autosave()


## 車往下沉一點、再浮回來（放一朵毒蕈上去的重量）
func _dip_cart() -> void:
	var t: Tween = site.create_tween()
	t.tween_property(site, "cart_dip", 0.06, 0.35)
	t.tween_interval(1.1)
	t.tween_property(site, "cart_dip", 0.0, 0.3)


## 自己放一朵採到的毒蕈上去試（劇本：玩家可以自己放一次，看上坡的繩與下坡的泥）：只是看，毒蕈拿得回來
func _on_weigh_used(by: PlayerController) -> void:
	by.gesture("reach", site.cart.global_position)
	_dip_cart()
	hud.show_banner("CH1_RAIL_WEIGH", 3.6)


# ---------------------------------------------------------------- 坡頂放繩

func _on_vine_chopped(_info: Dictionary) -> void:
	if rescue.rope_free:
		return
	var free: bool = rescue.chop_vine()
	site.show_vines(rescue.vines_cut)
	Sfx.play_at(level, "web_stick", RailSite.WINCH + Vector3.UP, -6.0, 0.08)
	# 砍斷的那一股：碎葉往砍的人那一邊飛
	RockDebris.burst(level, RailSite.WINCH + Vector3(0, 0.9, 0), (player.global_position - RailSite.WINCH).normalized() + Vector3.UP, 10, 0.12, VINE_BITS, Vector2(1.5, 4.0), 0.5)
	if not free:
		hud.show_banner(tr("CH1_RAIL_VINE_CUT").format({"have": rescue.vines_cut, "need": rescue.vines_needed()}), 1.2)
		return
	site.show_vines(RailRescue.VINES)
	site.show_rope_free(true, true)
	Game.session.set_flag(FLAG_ROPE, true)
	if rescue.plug_used:
		Game.session.state.items[PLUG_ITEM] = int(Game.session.state.items.get(PLUG_ITEM, 0)) - 1
		hud.show_banner("CH1_RAIL_PLUG_USED", 4.0)
	else:
		hud.show_banner("CH1_RAIL_ROPE_FREE", 3.2)
	Game.session.autosave()


# ---------------------------------------------------------------- 坡底接車

func _tree_down(by_treant: bool) -> void:
	site.topple()
	# 根部裂開的木屑；倒到棧橋上的那一下（RailSite.topple 的 0.9 秒裡第一次碰到約在一半）再揚一次
	RockDebris.burst(level, RailSite.DEAD_TREE + Vector3(0, 0.3, 0), Vector3.UP, 14, 0.15, RailSite.DEAD_BARK * 0.8, Vector2(2.0, 5.0))
	get_tree().create_timer(0.4, false, true).timeout.connect(func() -> void:
		RockDebris.burst(level, Vector3(RailSite.DEAD_TREE.x, RailSite.deck_y(RailSite.DEAD_TREE.x), RailSite.TRACK_Z - 0.5), Vector3.UP, 12, 0.13, RailSite.DEAD_BARK * 0.6, Vector2(1.5, 4.0))
		Sfx.play_at(level, "blunt_weak", RailSite.DEAD_TREE + Vector3(0, 1.5, 3.0), -3.0, 0.05))
	Game.session.set_flag(FLAG_RAMP, "tree")
	Sfx.play_at(level, "treant_fall", RailSite.DEAD_TREE + Vector3.UP, -2.0, 0.05)
	hud.show_banner("CH1_RAIL_TREE_DOWN", 3.2)
	if by_treant and sera.joined:
		hud.show_bark(sera, "BARK_SERA_TREE", 3.4, Sera.NAME_KEY)
	Game.session.autosave()


func _on_treant_slam(at: Vector3) -> void:
	if _flag(FLAG_TRIED) and not is_settled() and rescue.slam(at, RailSite.DEAD_TREE):
		_tree_down(true)


func _on_tree_chopped(_info: Dictionary) -> void:
	var can_fell: bool = explore.pack_alive("rail_mud") == 0
	if rescue.chop_tree(can_fell):
		_tree_down(false)
	elif not can_fell and not _tree_hinted:
		_tree_hinted = true
		hud.show_banner("CH1_RAIL_TREE_HINT", 3.6)


func _on_shield_used(_by: PlayerController) -> void:
	if not rescue.place_shield():
		return
	site.place_shield()
	Game.session.set_flag(FLAG_RAMP, "shield")
	hud.show_banner("CH1_RAIL_SHIELD_SET", 3.2)
	Game.session.autosave()


# ---------------------------------------------------------------- 最後一把煞車

## 最後那一下開始（route＝"top" 搖絞盤放繩／"bottom" 踩上去頂住車頭）。準備還沒好就不演
func start_final(route: String) -> void:
	if final_step != 0 or is_settled():
		return
	if (route == "top" and not rescue.top_ready()) or (route == "bottom" and not rescue.bottom_ready()):
		return
	final_route = route
	final_step = 1
	_final_t = 0.0
	level.lock_for_cutscene(true)
	# 演的這幾秒左上的目標與右上的清單先收起來（鏡頭不在玩家背後；頭上的字與等信號的提示照樣在）
	hud.objective_held = true
	# 演的這幾秒敵人不動（坡頂的狼、泥灘的樹人不會趁他定在原地的時候咬他）
	for e: Node in get_tree().get_nodes_in_group("enemies"):
		if e.is_physics_processing():
			e.set_physics_process(false)
			_paused_foes.append(e)
	if route == "bottom":
		# 坡底不再暗一下就站上橋面：看他踩著枯木（或盾）走上去
		_start_climb()
	else:
		hud.dim_blink(DIM.x, DIM.y, DIM.z, _pose_for_final)


## 坡底：踩著倒下來的枯木（從樹樁踩上去，順著樹幹走到橋面的邊）或架在斷軌上的盾（從斷口順著垂下來的斷軌走上去）走到車頭
func _start_climb() -> void:
	_pose_cast()
	player.sheathe(true)
	var from: Vector3 = Vector3(player.global_position.x, 0.0, player.global_position.z)
	_climb.clear()
	if rescue.ramp == "shield":
		_climb.append_array([Vector3(50.55, 0.28, RailSite.TRACK_Z), RailSite.SHIELD_SPOT + Vector3(0, 0.06, 0), Vector3(52.1, RailSite.deck_y(52.1), RailSite.TRACK_Z - 0.05)])
		_cut_to(RailSite.REACH_EYE + Vector3(0.6, 0.4, 0.6), RailSite.REACH_AIM + Vector3(0.6, 0.0, 0.0))
	else:
		var top_d: float = Vector2(RailSite.tree_run(), RailSite.deck_y(RailSite.DEAD_TREE.x) - RailSite.STUMP_HEIGHT).length()
		_climb.append_array([RailSite.log_step(0.0), RailSite.log_step(top_d * 0.5), RailSite.log_step(top_d - 0.15)])
		_cut_to(CLIMB_EYE, CLIMB_AIM)
	_climb.append(RailSite.stand_spot())
	_climb_done_t = -1.0
	var first: Vector3 = _climb[0]
	player.stand_at(from, atan2(-(first.x - from.x), -(first.z - from.z)))
	player.seat_walk = CLIMB_SPEED


## 一幀：往下一個點走；全部走完就弓著身頂住車頭、鏡頭換到阿展這一邊。回傳可以開始瞄了沒
func _climb_tick(delta: float) -> bool:
	if not _climb.is_empty():
		_walk_seat(player.global_position, _climb[0], delta)
		if player.seat_walk == 0.0:
			_climb.pop_front()
			if _climb.is_empty():
				player.move_seat(RailSite.stand_spot(), -PI * 0.5)
				player.puppet().set_pose("brace", 0.2)
				_cut_to(RailSite.FINAL_EYE, RailSite.FINAL_AIM)
				_climb_done_t = 0.0
				Sfx.play_at(level, "step_wood", player.global_position, -6.0, 0.1)
				hud.show_bark(azhan, "BARK_AZHAN_BRACE_WARN", 2.8, AZHAN_KEY)
			else:
				player.seat_walk = CLIMB_SPEED
		return false
	_climb_done_t += delta
	return _climb_done_t >= CLIMB_SETTLE


## 畫面黑的那一刻：諾恩收劍、站到位（坡底：橋面上弓著身頂住車頭；坡頂：握著絞盤的搖把）、席菈到阿展這一邊瞄著車扣、
## 阿展站到斷口邊上；鏡頭切過去（坡頂先看諾恩搖絞盤，再換到阿展這一邊）
func _pose_for_final() -> void:
	player.sheathe(true)
	if final_route == "bottom":
		player.stand_at(RailSite.stand_spot(), -PI * 0.5)
		player.puppet().set_pose("brace", 0.0)
		_cut_to(RailSite.FINAL_EYE, RailSite.FINAL_AIM)
	else:
		player.stand_at(RailSite.crank_spot() + Vector3(0, player.global_position.y, 0), PI * 0.5)
		player.puppet().set_pose("crank", 0.0)
		player.puppet().pose_speed = 1.0
		_crank_t = 0.0
		site.slide_cart(CRANK_LOWER, CRANK_SHOT_SEC, Tween.TRANS_SINE)
		_cut_to(RailSite.CRANK_EYE, RailSite.CRANK_AIM)
	_pose_cast()


## 席菈到阿展這一邊瞄著車扣、阿展站到斷口邊上
func _pose_cast() -> void:
	var mark: Vector3 = site.buckle.global_position
	sera.global_position = RailSite.SERA_SHOT + Vector3(0, sera.global_position.y, 0)
	sera.hold_at = RailSite.SERA_SHOT
	sera.hold_look = mark
	sera.rotation.y = atan2(-(mark.x - RailSite.SERA_SHOT.x), -(mark.z - RailSite.SERA_SHOT.z))
	azhan.pose = ""
	azhan.global_position = RailSite.AZHAN_PULL
	azhan.rotation.y = -PI * 0.5
	azhan.face(site.cart.global_position)


## 換鏡位（直接切，不滑回玩家的鏡頭）
func _cut_to(eye: Vector3, aim: Vector3) -> void:
	var old: FinisherCamera = final_camera
	final_camera = FinisherCamera.play_shot(level, eye, aim, 600.0, player.camera())
	if old != null and is_instance_valid(old):
		old.queue_free()


func promise_is_signal() -> bool:
	return str(Game.session.state.get_flag(FLAG_PROMISE, "")) == "warn_me"


## 等信號的時候畫面下方的提示（InteractPrompt 問的；這時候是過場、玩家不能動，所以要 in_cutscene 才顯示得出來）
func interact_hint() -> Dictionary:
	if final_step == 2 and promise_is_signal():
		return {"fmt": tr("HINT_RAIL_SIGNAL"), "action": Interactable.ACTION, "progress": -1.0, "in_cutscene": true}
	if brace_open():
		return {"fmt": tr("HINT_RAIL_BRACE"), "action": Interactable.ACTION, "progress": -1.0, "in_cutscene": true}
	return {}


## 坡底：車扣彈開了、還沒頂住、還來得及
func brace_open() -> bool:
	return final_step == 4 and final_route == "bottom" and not _braced and _final_t < BRACE_WINDOW


## 玩家頂住車頭（按鍵，或測試直接叫）
func brace() -> void:
	if not brace_open():
		return
	_braced = true
	_braced_at = _final_t
	Sfx.play_at(level, "step_wood", player.global_position, -3.0, 0.05)
	hud.show_banner("CH1_RAIL_BRACED", 1.6)


## 玩家給信號（按鍵，或測試直接叫）
func give_signal() -> void:
	if final_step == 2 and promise_is_signal():
		_fire()


## 坡頂：搖把跟著諾恩的手轉（有模型照 crank 動作播到哪；沒有就照時間）
func _turn_crank(delta: float) -> void:
	var phase: float = player.puppet().pose_phase()
	if phase < 0.0:
		_crank_t += delta * player.puppet().pose_speed
		phase = _crank_t / RailSite.CRANK_SEC
	site.set_crank(phase * TAU)


func _tick_final(delta: float) -> void:
	_final_t += delta
	var top: bool = final_route == "top"
	if top and final_step <= 5 and (final_step > 1 or _final_t > DIM.x):
		_turn_crank(delta)
	match final_step:
		1:
			var aim_now: bool = _final_t >= DIM.x + DIM.y + DIM.z + CRANK_SHOT_SEC if top else _climb_tick(delta)
			if aim_now:
				final_step = 2
				_final_t = 0.0
				if top:
					# 繩放夠了：握著搖把不動，鏡頭換到阿展這一邊
					player.puppet().pose_speed = 0.0
					_cut_to(RailSite.FINAL_EYE, RailSite.FINAL_AIM)
				sera.puppet().play_action("shoot")
				sera.puppet().pause_at(AIM_HOLD)
				if promise_is_signal():
					hud.show_bark(sera, "BARK_SERA_WAIT", 4.0, Sera.NAME_KEY)
				else:
					hud.show_bark(sera, "BARK_SERA_DUCK", 2.4, Sera.NAME_KEY)
					player.puppet().head = "down"
		2:
			if promise_is_signal():
				if Input.is_action_just_pressed(Interactable.ACTION) or _final_t >= _signal_max:
					_fire()
			elif _final_t >= DUCK_SEC:
				_fire()
		3:
			# 藥瓶自己飛（SeraVial），打中發 shattered；沒發（瓶子不見了）也照時間往下走
			if _final_t >= VIAL_SEC + 0.3:
				_on_buckle_hit()
		4:
			if not top:
				if not _braced:
					# 還沒頂住：車一直往下壓、他被推著退；時間到了就接車失手
					if _final_t > 0.3:
						site.cart_slide += BRACE_CREEP * delta
					if Input.is_action_just_pressed(Interactable.ACTION) or (_auto_brace and _final_t >= 0.5):
						brace()
					elif _final_t >= BRACE_WINDOW:
						_fail_catch()
						return
				player.move_seat(RailSite.stand_spot(site.cart_slide))
			if not _pulling and _final_t >= PULL_AT:
				_pulling = true
				azhan.gesture("pull")
			if not _hauled and _final_t >= (HAUL_AT if top else maxf(HAUL_AT, _braced_at + 0.3)) and (top or _braced):
				_hauled = true
				site.set_brake(0.45)
				Sfx.play_at(level, "door_creak", site.cart.global_position, -6.0, 0.05)
				hud.show_bark(azhan, "BARK_AZHAN_BRAKE", 2.4, AZHAN_KEY)
			if _final_t >= CORD_FLY_SEC:
				_follow_hand(delta)
			if _final_t >= (BRAKE_SEC if top else maxf(BRAKE_SEC, _braced_at + 1.4)) and _hauled:
				_start_descent()
		7:
			# 接車失手：車翻進泥灘、他被撞下橋面（演完放開，走到車旁扳回來）
			if _final_t >= FAIL_SEC:
				_end_fail()
		8:
			# 扳車：兩人把陷在泥裡的車扳起來，畫面暗一下推回主軌
			if _final_t >= PRY_SEC + 0.3:
				final_step = 9
				_final_t = 0.0
				hud.dim_blink(DIM.x, DIM.y, DIM.z, _park_after_pry)
		9:
			if _final_t >= DIM.x + DIM.y + DIM.z + PULL_HOME_SEC:
				_finish_final()
		5:
			_follow_hand(delta)
			if top:
				if _final_t >= LOWER_SEC:
					# 放到主軌上了：阿展把拉桿拉到底，畫面暗一下諾恩從坡頂下來
					final_step = 6
					_final_t = 0.0
					_set_brake_home()
					hud.dim_blink(DIM.x, DIM.y, DIM.z, _bring_down)
			else:
				if _final_t < HOP_SEC:
					# 從橋面跳下來（一道小弧）
					var k: float = _final_t / HOP_SEC
					var from: Vector3 = RailSite.stand_spot(LURCH.x)
					player.move_seat(from.lerp(HOP_TO, k) + Vector3.UP * sin(k * PI) * 0.35)
				elif not _mired:
					player.move_seat(HOP_TO)
					if _final_t >= HOP_SEC + SLIP_SEC:
						_mire()
				if _mired and player.seat_walk > 0.0:
					_walk_seat(player.global_position, _push_spot(PUSH_OFFSET_N), delta)
				if _mired and _final_t >= HOP_SEC + SLIP_SEC + MIRED_SEC:
					_start_push()
		6:
			_follow_hand(delta)
			if top:
				if _final_t >= DIM.x + DIM.y + DIM.z:
					_finish_final()
			else:
				if _pushing:
					player.move_seat(_push_spot(PUSH_OFFSET_N))
					var at: Vector3 = _push_spot(PUSH_OFFSET_S)
					sera.global_position = Vector3(at.x, sera.global_position.y, at.z)
				if _pushing and _final_t >= PUSH_SEC:
					# 推出軟泥了：兩人放手站起來，車自己滑回主軌
					_pushing = false
					player.puppet().set_pose("", 0.25)
					sera.puppet().set_pose("", 0.25)
					sera.set_physics_process(true)
					sera.hold_at = sera.global_position
					sera.hold_look = RailSite.cart_spot(true)
					player.move_seat(player.global_position, PI * 0.5)
					var roll: Tween = site.create_tween()
					roll.tween_property(site, "cart_slide", RailSite.slide_to(RailSite.CART_HOME_X), ROLL_SEC).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
					get_tree().create_timer(ROLL_SEC * 0.55, false, true).timeout.connect(_set_brake_home)
				if _final_t >= PUSH_SEC + ROLL_SEC + 0.3:
					_finish_final()


## 席菈擊發：一瓶從弩口飛向車扣（跟射諾恩的是同一種瓶子，只是不上狀態；坡底那一條剛好從他耳邊擦過去）
func _fire() -> void:
	final_step = 3
	_final_t = 0.0
	_pulling = false
	_hauled = false
	sera.puppet().release_hold()
	var from: Vector3 = sera.crossbow().global_position if sera.crossbow() != null else sera.global_position + Vector3.UP * 1.2
	SeraVial.launch_at(level, from, site.buckle.global_position, VIAL_SEC, VIAL_ARC).shattered.connect(_on_buckle_hit)
	Sfx.play_at(level, "vial_shot", from, -5.0)


## 藥瓶打上車扣：扣子彈開、車往下滑一小步就被頂住（坡底）／被繩拉住（坡頂），煞車繩甩向阿展
func _on_buckle_hit() -> void:
	if final_step != 3:
		return
	final_step = 4
	_final_t = 0.0
	_braced = false
	_braced_at = 0.0
	player.puppet().head = ""
	site.cart_stuck = false
	site.pop_buckle(RailSite.CORD_CATCH, CORD_FLY_SEC)
	site.slide_cart(LURCH.y if final_route == "top" else LURCH.x, 0.3)
	Sfx.play_at(level, "iron_clang", site.cart.global_position, -9.0, 0.05)
	RockDebris.burst(level, site.buckle.global_position, Vector3.UP, 8, 0.07, BUCKLE_GOLD, Vector2(2.0, 5.0), 2.5)


## 連拍用：跳過前面，直接擺成煞車剛拉住的樣子（車扣彈開、車滑了一小步、繩在阿展手上），開始往下走
func _jump_to_descent(route: String) -> void:
	final_route = route
	level.lock_for_cutscene(true)
	hud.objective_held = true
	for e: Node in get_tree().get_nodes_in_group("enemies"):
		if e.is_physics_processing():
			e.set_physics_process(false)
			_paused_foes.append(e)
	_pose_for_final()
	site.cart_stuck = false
	site.cart_slide = LURCH.y if route == "top" else LURCH.x
	site.pop_buckle(RailSite.CORD_CATCH, 0.05)
	site.set_brake(0.05)
	if route == "bottom":
		player.move_seat(RailSite.stand_spot(site.cart_slide))
	_start_descent()


## 接車失手：車把他撞下橋面、翻出棧橋北邊的邊、滑進底下的泥灘；煞車繩從阿展手上被扯走
func _fail_catch() -> void:
	final_step = 7
	_final_t = 0.0
	if _burst_on_fail:
		App.burst_start_in(1)
	site.wreck_cart(WRECK_SEC)
	player.puppet().set_pose("", 0.1)
	player.puppet().head = ""
	var from: Vector3 = player.global_position
	player.move_seat(from, atan2(-(from.x - KNOCK_TO.x), -(from.z - KNOCK_TO.z)))
	var knock: Tween = create_tween()
	knock.tween_method(func(k: float) -> void: player.move_seat(from.lerp(KNOCK_TO, k) + Vector3.UP * sin(k * PI) * 0.45), 0.0, 1.0, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	Sfx.play_at(level, "blunt", player.global_position, -4.0, 0.05)
	azhan.puppet.stop_action()
	hud.show_bark(azhan, "BARK_AZHAN_RUNAWAY", 2.6, AZHAN_KEY)
	_cut_to(CLIMB_EYE, RailSite.WRECK_SPOT + Vector3(-1.2, 0.8, 1.2))
	get_tree().create_timer(WRECK_SEC, false, true).timeout.connect(func() -> void:
		RockDebris.burst(level, RailSite.WRECK_SPOT + Vector3(0, 0.2, 0), Vector3.UP, 20, 0.12, MUD_BITS, Vector2(2.0, 4.5), 0.8)
		Sfx.play_at(level, "slime_splat", RailSite.WRECK_SPOT, 0.0, 0.05)
		Sfx.play_at(level, "treant_fall", RailSite.WRECK_SPOT, -8.0, 0.1))


## 接車失手演完：記下來（讀檔也在泥灘裡）、放開，叫玩家繞下去扳回來
func _end_fail() -> void:
	final_step = 0
	Game.session.set_flag(FLAG_MIRED, true)
	if final_camera != null and is_instance_valid(final_camera):
		final_camera.hold_sec = 0.0
	final_camera = null
	player.stand_up()
	player.sheathe(false)
	sera.hold_at = Vector3.INF
	sera.hold_look = Vector3.INF
	level.lock_for_cutscene(false)
	hud.objective_held = false
	for e: Node in _paused_foes:
		if is_instance_valid(e):
			e.set_physics_process(true)
	_paused_foes.clear()
	hud.show_banner("CH1_RAIL_WRECKED", 4.0)
	if sera.joined:
		hud.show_bark(sera, "BARK_SERA_WRECKED", 4.0, Sera.NAME_KEY)
	Game.session.autosave()


## 扳車：走到陷在泥灘裡的車旁按互動——兩人弓著身頂住車側，把它扳起來
func _start_pry() -> void:
	if final_step != 0 or is_settled() or not _flag(FLAG_MIRED):
		return
	final_route = "bottom"
	final_step = 8
	_final_t = 0.0
	level.lock_for_cutscene(true)
	hud.objective_held = true
	for e: Node in get_tree().get_nodes_in_group("enemies"):
		if e.is_physics_processing():
			e.set_physics_process(false)
			_paused_foes.append(e)
	_cut_to(CLIMB_EYE, RailSite.WRECK_SPOT + Vector3(0, 0.6, 0))
	var wreck: Vector3 = RailSite.WRECK_SPOT
	var side: Vector3 = Vector3(sin(RailSite.WRECK_ROT.y), 0.0, cos(RailSite.WRECK_ROT.y))
	var me: Vector3 = Vector3(wreck.x, 0.0, wreck.z) - side * 0.95
	player.sheathe(true)
	player.stand_at(me, atan2(-(wreck.x - me.x), -(wreck.z - me.z)))
	player.puppet().set_pose("brace", 0.2)
	if sera.joined:
		var her: Vector3 = Vector3(wreck.x, sera.global_position.y, wreck.z) + side * 0.95 + Vector3(0.35, 0, -0.2)
		sera.set_physics_process(false)
		sera.velocity = Vector3.ZERO
		sera.puppet().set_move_speed(0.0)
		sera.global_position = her
		sera.rotation.y = atan2(-(wreck.x - her.x), -(wreck.z - her.z))
		sera.puppet().set_pose("brace", 0.2)
		hud.show_bark(sera, "BARK_SERA_PUSH", 2.0, Sera.NAME_KEY)
	var from_rot: Vector3 = site.cart.rotation
	var up_rot: Vector3 = Vector3(0.0, RailSite.WRECK_ROT.y, 0.0)
	var from: Vector3 = site.cart.position
	var lift: Tween = site.create_tween()
	lift.tween_interval(0.25)
	lift.tween_method(func(k: float) -> void:
		site.cart.rotation = from_rot.lerp(up_rot, k)
		site.cart.position = from.lerp(Vector3(from.x, 0.16, from.z), k), 0.0, 1.0, PRY_SEC - 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	Sfx.play_at(level, "swamp_bubble", wreck, -4.0, 0.1)
	Sfx.play_at(level, "door_creak", wreck, -8.0, 0.1)


## 扳起來了、畫面黑的那一刻：車推回主軌、三個人在車旁；阿展用左手把煞車拉到底
func _park_after_pry() -> void:
	site.park_cart()
	site.lever.rotation.z = RailSite.LEVER_LOOSE
	player.puppet().set_pose("", 0.0)
	_stand_by_cart()
	if not sera.is_physics_processing():
		sera.set_physics_process(true)
	sera.puppet().set_pose("", 0.0)
	sera.global_position = Vector3(RailSite.CART_HOME_X + 2.6, sera.global_position.y, RailSite.TRACK_Z + 2.4)
	azhan.pose = ""
	azhan.global_position = RailSite.AZHAN_BRAKE
	azhan.face(site.cart.global_position)
	if final_camera != null and is_instance_valid(final_camera):
		final_camera.queue_free()
	final_camera = null
	player.snap_camera()
	get_tree().create_timer(DIM.z, false, true).timeout.connect(func() -> void:
		azhan.gesture("pull")
		get_tree().create_timer(HAUL_AT, false, true).timeout.connect(func() -> void:
			site.set_brake(0.45)
			Sfx.play_at(level, "door_creak", site.cart.global_position, -6.0, 0.05)
			hud.show_bark(azhan, "BARK_AZHAN_BRAKE", 2.4, AZHAN_KEY)))


## 繩頭在阿展手上：跟著那隻手（往下拉、退開的時候也拉著）
func _follow_hand(delta: float) -> void:
	var hand: Node3D = azhan.puppet.hand("L")
	var grip: Vector3 = hand.global_position if hand != null else azhan.global_position + Vector3(0.2, 1.3, 0.0)
	site.cord_end = site.cord_end.lerp(grip, minf(delta * 14.0, 1.0))


## 煞車拉住了：車還在斷掉的棧橋上。從南邊的鏡頭看它回到主軌——阿展把拉桿放鬆一半、退開（繩還在手上）；
## 坡頂：諾恩接著搖，繩把車一路放下來；坡底：諾恩跳下橋面，車自己滑下來
func _start_descent() -> void:
	final_step = 5
	_final_t = 0.0
	_mired = false
	_pushing = false
	_cut_to(RailSite.DESCENT_EYE, RailSite.DESCENT_AIM)
	azhan.walk_to(AZHAN_EASE, 1.4)
	site.lever.create_tween().tween_property(site.lever, "rotation:z", LEVER_EASE, 0.35)
	Sfx.play_at(level, "door_creak", site.cart.global_position, -9.0, 0.08)
	sera.hold_look = site.cart.global_position
	var down: Tween = site.create_tween()
	if final_route == "top":
		player.puppet().pose_speed = 1.0
		down.tween_property(site, "cart_slide", RailSite.slide_to(RailSite.CART_HOME_X), LOWER_SEC).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	else:
		# 放手、轉身往西北跳下去
		player.puppet().set_pose("", 0.15)
		player.puppet().head = ""
		player.move_seat(player.global_position, atan2(-(HOP_TO.x - player.global_position.x), -(HOP_TO.z - player.global_position.z)))
		down.tween_interval(HOP_SEC * 0.6)
		down.tween_property(site, "cart_slide", RailSite.slide_to(RailSite.MUD_STOP_X), SLIP_SEC + HOP_SEC * 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


## 坡底：車頭插進斷口底下的軟泥、停住（泥濺起來）；兩人走到車尾
func _mire() -> void:
	_mired = true
	var sink: Tween = site.create_tween()
	sink.tween_property(site, "cart_mud", 1.0, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var nose: Vector3 = site.cart.global_transform * Vector3(-RailSite.CART_LEN * 0.5, 0.1, 0.0)
	RockDebris.burst(level, nose, Vector3(-0.6, 1.0, 0.0), 16, 0.11, MUD_BITS, Vector2(1.5, 3.5), 0.6)
	Sfx.play_at(level, "slime_splat", nose, -2.0, 0.05)
	Sfx.play_at(level, "swamp_bubble", nose, -8.0)
	hud.show_banner("CH1_RAIL_MIRED", 2.6)
	player.seat_walk = 1.4
	sera.hold_at = _push_spot(PUSH_OFFSET_S)
	sera.hold_look = site.cart.global_position


## 推車的時候站哪（車尾的北邊／南邊；跟著車）
func _push_spot(offset: Vector3) -> Vector3:
	return Vector3(RailSite.CART_X - site.cart_slide, 0.05, RailSite.TRACK_Z) + offset


## 定在原地的諾恩一步一步走到 to（腳步照 seat_walk 播、面向走的方向）；到了就停（seat_walk 歸零）
func _walk_seat(from: Vector3, to: Vector3, delta: float) -> void:
	var step: Vector3 = Vector3(to.x - from.x, 0.0, to.z - from.z)
	var dist: float = step.length()
	if dist < 0.04:
		player.seat_walk = 0.0
		player.move_seat(to)
		return
	var move: float = minf(player.seat_walk * delta, dist)
	var k: float = move / dist
	player.move_seat(Vector3(from.x + step.x * k, lerpf(from.y, to.y, k), from.z + step.z * k), atan2(-step.x, -step.z))


## 坡底：兩人弓著身頂住車尾，把車推出軟泥（她不再自己走：位置跟著車）
func _start_push() -> void:
	final_step = 6
	_final_t = 0.0
	_pushing = true
	player.seat_walk = 0.0
	player.move_seat(_push_spot(PUSH_OFFSET_N), PI * 0.5)
	player.puppet().set_pose("brace", 0.2)
	sera.set_physics_process(false)
	sera.velocity = Vector3.ZERO
	sera.puppet().set_move_speed(0.0)
	sera.global_position = _push_spot(PUSH_OFFSET_S) + Vector3(0, sera.global_position.y - 0.05, 0)
	sera.rotation.y = PI * 0.5
	sera.puppet().set_pose("brace", 0.2)
	var push: Tween = site.create_tween().set_parallel(true)
	push.tween_property(site, "cart_mud", 0.0, PUSH_SEC * 0.6).set_trans(Tween.TRANS_SINE).set_delay(0.2)
	push.tween_property(site, "cart_slide", RailSite.slide_to(PUSH_TO_X), PUSH_SEC - 0.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT).set_delay(0.2)
	Sfx.play_at(level, "swamp_bubble", site.cart.global_position, -6.0, 0.1)
	hud.show_bark(sera, "BARK_SERA_PUSH", 2.0, Sera.NAME_KEY)


## 車停在主軌上了：阿展把拉桿拉到底
func _set_brake_home() -> void:
	site.set_brake(0.3)
	Sfx.play_at(level, "iron_clang", site.cart.global_position, -10.0, 0.05)


## 坡頂：畫面黑的那一刻諾恩從坡頂下來、站到車旁邊
func _bring_down() -> void:
	player.puppet().pose_speed = 1.0
	_stand_by_cart()
	sera.hold_at = Vector3.INF
	sera.global_position = Vector3(RailSite.CART_HOME_X + 2.6, sera.global_position.y, RailSite.TRACK_Z + 2.4)
	if final_camera != null and is_instance_valid(final_camera):
		final_camera.queue_free()
	final_camera = null
	player.snap_camera()


## 畫面黑的那一刻把諾恩擺到主軌上的車旁邊，面向車與阿展（鏡頭在他背後看過去）
func _stand_by_cart() -> void:
	var at: Vector3 = Vector3(RailSite.CART_HOME_X + 1.6, 0.05, RailSite.TRACK_Z + 1.5)
	var look: Vector3 = (RailSite.cart_spot(true) + RailSite.AZHAN_BRAKE) * 0.5
	player.stand_at(at, atan2(-(look.x - at.x), -(look.z - at.z)))
	player.stand_up()


## 演完：車停在主軌上、記下走的是哪一條、鏡頭回到玩家、放開，接救完車那段話
func _finish_final() -> void:
	final_step = 0
	_pushing = false
	if final_camera != null and is_instance_valid(final_camera):
		final_camera.hold_sec = 0.0
	final_camera = null
	Game.session.set_flag(FLAG_ROUTE, final_route)
	_settle(true)
	player.puppet().pose_speed = 1.0
	player.puppet().head = ""
	player.puppet().set_pose("", 0.2)
	player.stand_up()
	player.sheathe(false)
	if not sera.is_physics_processing():
		sera.set_physics_process(true)
	sera.puppet().set_pose("", 0.2)
	sera.hold_at = Vector3.INF
	sera.hold_look = Vector3.INF
	level.lock_for_cutscene(false)
	hud.objective_held = false
	for e: Node in _paused_foes:
		if is_instance_valid(e):
			e.set_physics_process(true)
	_paused_foes.clear()
	hud.show_banner("CH1_RAIL_SAVED", 3.0)
	Game.session.autosave()
	Game.start_dialogue(SAVED_DIALOGUE)


## 車救下來之後的樣子（讀檔也叫）：車在主軌上、阿展站在車旁邊（live＝剛演完：他自己走過去，不是直接擺過去）
func _settle(live: bool = false) -> void:
	site.park_cart()
	site.show_vines(RailRescue.VINES if rescue.rope_free else 0)
	azhan.pose = ""
	if live:
		azhan.walk_to(RailSite.AZHAN_BRAKE, 1.2)
	else:
		azhan.global_position = RailSite.AZHAN_BRAKE
		azhan.face(site.cart.global_position)
	if _flag(FLAG_PACKED):
		for rack: MeshInstance3D in site.racks:
			rack.visible = false


func _on_dialogue_ended(dialogue_id: String) -> void:
	if dialogue_id == SAVED_DIALOGUE:
		Game.session.autosave()
		# 蕈已經採滿：講完他就拆杯架裝藥材（還沒採滿：「齊了再過來」）
		if can_pack():
			get_tree().create_timer(0.3, false, true).timeout.connect(start_pack)


# ---------------------------------------------------------------- 裝藥材

## 車停穩、蕈採滿、還沒裝
func can_pack() -> bool:
	return is_saved() and not _flag(FLAG_PACKED) and not packing and int(Game.session.state.get_flag(ForestExplore.FLAG_MUSHROOMS, 0)) >= ForestExplore.MUSHROOM_NEED


## 阿展把五個杯架從車上拆下來、一個一個放進籃子，每一個裝一份夜光毒蕈，最後把籃子遞給諾恩（劇本：此時祭壇方向傳來慘叫——
## 旗標 ch1.cart_packed 一設，任務就往祭壇走）。從南邊的鏡頭看，這幾秒是過場
func start_pack() -> void:
	if not can_pack():
		return
	packing = true
	hud.objective_held = true
	FinisherCamera.play_shot(level, PACK_EYE, PACK_AIM, PACK_SEC, player.camera())
	azhan.global_position = PACK_STAND
	azhan.face(site.cart.global_position)
	var crate: Node3D = _pack_crate()
	for i: int in site.racks.size():
		get_tree().create_timer(PACK_FIRST + PACK_STEP * float(i), false, true).timeout.connect(func() -> void: _pack_one(i, crate))
	get_tree().create_timer(PACK_FIRST + PACK_STEP * float(site.racks.size()) + 0.2, false, true).timeout.connect(func() -> void:
		azhan.face(player.global_position)
		azhan.gesture("give"))
	get_tree().create_timer(PACK_SEC, false, true).timeout.connect(func() -> void:
		crate.queue_free()
		packing = false
		hud.objective_held = false
		hud.show_banner("CH1_RAIL_PACKED", 3.0)
		Game.session.set_flag(FLAG_PACKED, true)
		Game.session.autosave())


## 地上那個籃子（城裡藥房的同一種木籃；模型不在就是一個盒子）
func _pack_crate() -> Node3D:
	var crate := Node3D.new()
	crate.name = "PackCrate"
	crate.position = PACK_CRATE
	var look: Node3D = PropModels.instance(TownStreet.BASKET_MODEL)
	if look == null:
		look = MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.6, 0.35, 0.45)
		(look as MeshInstance3D).mesh = box
		look.position = Vector3(0, 0.17, 0)
	else:
		look.scale = Vector3.ONE * TownStreet.BASKET_SCALE
	crate.add_child(look)
	var glow := OmniLight3D.new()
	glow.name = "Glow"
	glow.light_color = PACK_GLOW
	glow.light_energy = 0.0
	glow.omni_range = 2.4
	glow.position = Vector3(0, 0.5, 0)
	crate.add_child(glow)
	level.add_child(crate)
	return crate


## 第 i 個杯架：他伸手拆下來，飛進籃子，裡面亮起一份毒蕈
func _pack_one(i: int, crate: Node3D) -> void:
	if not is_instance_valid(crate):
		return
	azhan.gesture("reach")
	var rack: MeshInstance3D = site.racks[i]
	var from: Vector3 = rack.global_position
	var to: Vector3 = crate.global_position + Vector3(-0.2 + 0.1 * float(i), 0.3, 0.06 * float(i % 2) - 0.03)
	rack.top_level = true
	rack.global_position = from
	var t: Tween = rack.create_tween()
	t.tween_method(func(k: float) -> void: rack.global_position = from.lerp(to, k) + Vector3.UP * sin(k * PI) * 0.35, 0.0, 1.0, PACK_FLY)
	t.tween_callback(func() -> void:
		var bit := MeshInstance3D.new()
		bit.name = "Mushroom"
		var cap := SphereMesh.new()
		cap.radius = 0.06
		cap.height = 0.07
		var mat := StandardMaterial3D.new()
		mat.albedo_color = PACK_GLOW
		mat.emission_enabled = true
		mat.emission = PACK_GLOW
		mat.emission_energy_multiplier = 2.5
		cap.material = mat
		bit.mesh = cap
		bit.position = Vector3(0, 0.07, 0)
		rack.add_child(bit)
		(crate.get_node("Glow") as OmniLight3D).light_energy = 0.35 * float(i + 1)
		Sfx.play_at(level, ForestExplore.PICK_SFX, to, -9.0, 0.08))
	# 杯架跟著籃子一起交出去（籃子收掉時一起不見）
	t.tween_callback(func() -> void:
		var at: Vector3 = rack.global_position
		rack.top_level = false
		rack.reparent(crate)
		rack.global_position = at)
