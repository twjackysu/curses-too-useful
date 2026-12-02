class_name SeraField
extends PoisonMist
## 席菈往敵陣射的負面領域（劇本：「將調配失敗的危險藥水瓶……射向敵陣引爆負面領域」；D-320）：
## 藥瓶砸在敵人堆裡，冒出一團會散的毒霧（PoisonMist：畫法、讓諾恩上狀態都照毒霧）。
## 在裡面的敵人一直掉血（照牠的最大生命算，不會後仰、不會打斷）、走得慢；諾恩走進去就中【sera_field】（緩速＋中毒 → 反轉成跑得快＋回血）。
## 數值在 data/combat/tuning.json 的 sera.field_*。

const SOURCE: String = "sera_field"
## 敵人走多快（平常的幾倍）：每一幀在霧裡就刷新，離開之後 SLOW_LINGER 秒恢復
const SLOW_LINGER: float = 0.4

## 這一團霧總共讓敵人掉了多少血（測試用）
var dealt: float = 0.0


static func spawn(parent: Node, at: Vector3) -> SeraField:
	var f := SeraField.new()
	f.name = "SeraField"
	f.radius = CombatTuning.num("sera.field_radius", 2.6)
	f.source_id = SOURCE
	f.life = CombatTuning.num("sera.field_sec", 7.0)
	f.thickness = 0.8
	parent.add_child(f)
	f.global_position = at
	f.zone.center = at
	return f


func _physics_process(delta: float) -> void:
	super(delta)
	if not is_inside_tree() or zone == null or zone.expired() or Game.is_player_locked():
		return
	var dps: float = CombatTuning.num("sera.field_dps", 0.035)
	var slow: float = CombatTuning.num("sera.field_slow", 0.55)
	for n: Node in get_tree().get_nodes_in_group("enemies"):
		var e := n as EnemyActor
		if e == null or e.health.is_dead() or not zone.contains(e.global_position):
			continue
		dealt += e.health.apply_status_damage(e.health.max_hp * dps * delta, {"source": self, "kind": "field"})
		e.slow_down(slow, SLOW_LINGER)
