class_name ParticleLook
extends RefCounted
## 粒子共用的外觀：所有 CPUParticles3D 的面片都要有圓形貼圖。
## 沒有貼圖的 QuadMesh 粒子是硬邊方塊，一眼就看得出是方形面片（第 13 輪在倒地粉塵發現）。
## - soft_dot()：中心白、往外慢慢透明——雪粉、灰粉、石粉、化灰的灰燼。
## - hot_dot()：中心一小塊全亮、邊緣很快淡掉——火星；搭配加法混色，疊在一起會更亮（有 glow 時會發光）。
## - puff()：一團一團鼓起來的雲（幾個軟圓疊在一起、邊緣不規則）——煙霧彈的煙；配 BILLBOARD_PARTICLES＋隨機角度，每一團長得不一樣。
## 貼圖只建一次、大家共用（32×32，很小；puff 64×64）。

static var _soft: GradientTexture2D
static var _hot: GradientTexture2D
static var _puff: ImageTexture
## puff 的幾個軟圓：(中心 x, 中心 y, 半徑, 濃淡)，以貼圖寬為 1；中間一團大的、旁邊幾團小的鼓出來。
## 疊法是「機率的或」（1 − Π(1 − 每一團)）：重疊的地方慢慢變濃、不會一顆一顆分開（D-320：第一版取最大值，看起來像一串泡泡）
const PUFF_LOBES: Array[Vector4] = [Vector4(0.5, 0.52, 0.3, 1.0), Vector4(0.32, 0.44, 0.2, 0.9), Vector4(0.67, 0.4, 0.21, 0.95),
	Vector4(0.4, 0.69, 0.19, 0.8), Vector4(0.68, 0.66, 0.18, 0.85), Vector4(0.52, 0.28, 0.18, 0.8), Vector4(0.27, 0.62, 0.14, 0.6)]
const PUFF_PEAK: float = 0.7
const PUFF_SOFT: float = 0.8


static func soft_dot() -> GradientTexture2D:
	if _soft == null:
		_soft = _radial([[0.0, 1.0], [0.45, 0.55], [1.0, 0.0]])
	return _soft


static func hot_dot() -> GradientTexture2D:
	if _hot == null:
		_hot = _radial([[0.0, 1.0], [0.3, 0.9], [0.65, 0.25], [1.0, 0.0]])
	return _hot


static func puff() -> ImageTexture:
	if _puff == null:
		var size: int = 64
		var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
		for y: int in size:
			for x: int in size:
				var uv := Vector2((float(x) + 0.5) / float(size), (float(y) + 0.5) / float(size))
				var clear: float = 1.0
				for lobe: Vector4 in PUFF_LOBES:
					var k: float = clampf(1.0 - uv.distance_to(Vector2(lobe.x, lobe.y)) / lobe.z, 0.0, 1.0)
					clear *= 1.0 - PUFF_PEAK * lobe.w * pow(k * k * (3.0 - 2.0 * k), PUFF_SOFT)
				img.set_pixel(x, y, Color(1, 1, 1, 1.0 - clear))
		_puff = ImageTexture.create_from_image(img)
	return _puff


## 粒子面片的材質：不受光、面向鏡頭、帶 alpha、吃粒子的顏色漸層。
## additive：加法混色（火星、冷光）；否則是一般透明（粉塵、灰燼）。
static func material(color: Color, additive: bool = false,
		billboard: BaseMaterial3D.BillboardMode = BaseMaterial3D.BILLBOARD_ENABLED) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = billboard
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = color
	mat.albedo_texture = hot_dot() if additive else soft_dot()
	if additive:
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	return mat


## 整理一棵樹底下所有 CPUParticles3D 面片的材質（測試用：確認沒有硬邊方塊）。
static func untextured(root: Node) -> Array[String]:
	var bad: Array[String] = []
	_collect_untextured(root, bad)
	return bad


static func _collect_untextured(n: Node, bad: Array[String]) -> void:
	if n is CPUParticles3D:
		var ps := n as CPUParticles3D
		var mat: StandardMaterial3D = null
		if ps.mesh != null:
			mat = ps.mesh.surface_get_material(0) as StandardMaterial3D
		if mat == null or mat.albedo_texture == null:
			bad.append(String(ps.name))
	for c: Node in n.get_children():
		_collect_untextured(c, bad)


static func _radial(stops: Array) -> GradientTexture2D:
	var g := Gradient.new()
	# Gradient 預設有 0 和 1 兩個點：先改這兩個，中間的再加
	var first: Array = stops[0]
	var last: Array = stops[stops.size() - 1]
	g.set_offset(0, float(first[0]))
	g.set_color(0, Color(1, 1, 1, float(first[1])))
	g.set_offset(1, float(last[0]))
	g.set_color(1, Color(1, 1, 1, float(last[1])))
	for i: int in range(1, stops.size() - 1):
		var s: Array = stops[i]
		g.add_point(float(s[0]), Color(1, 1, 1, float(s[1])))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 32
	t.height = 32
	return t
