shader_type spatial;
// 「會走的金光」一路留下的齒痕（ForestExplore.glint_marks）：平放在地上的一片，畫一排四個發光的牙洞排成弧——
// 兩片一對（上下顎，弧往外彎），沿著牠走的路一對一對。INSTANCE_CUSTOM.r＝這一對在路線上的哪裡（0 起點～1 寶箱前）、
// .g＝這一片是哪一邊（±1，弧往外彎）。一道亮光照著 r 從起點往寶箱那頭一直流過去：走丟了看得出往哪走。
// fog_disabled：加法混色的面片吃到霧，整片（連沒有光的四個角）會加上一層霧的顏色，看得出是一塊方的。
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec3 color : source_color = vec3(1.0, 0.8, 0.3);
uniform float strength = 1.0;
// 亮光一秒往前流多少（整條路線＝1）、整條路線上同時有幾道
uniform float flow = 0.12;
uniform float waves = 3.0;

varying float along;
varying float side;

void vertex() {
	along = INSTANCE_CUSTOM.r;
	side = INSTANCE_CUSTOM.g;
}

void fragment() {
	// x 沿著前進的方向、y 往這一片的外側
	vec2 p = (UV - 0.5) * 2.0;
	p.y *= side;
	float teeth = 0.0;
	for (int i = 0; i < 4; i++) {
		float x = (float(i) - 1.5) * 0.36;
		// 弧：中間的牙靠外、兩端往內彎（上下顎對著咬的形狀）；兩端的（犬齒）大一點
		vec2 c = vec2(x, 0.18 - 0.55 * x * x);
		float r = abs(x) > 0.4 ? 0.15 : 0.11;
		teeth += smoothstep(r, r * 0.35, length((p - c) * vec2(1.0, 1.25)));
	}
	float halo = exp(-dot(p, p) * 2.6) * 0.22;
	float t = fract(along * waves - TIME * flow * waves);
	float pulse = 0.6 + 1.4 * exp(-pow((t - 0.5) / 0.07, 2.0));
	float edge = 1.0 - smoothstep(0.85, 1.0, max(abs(p.x), abs(p.y)));
	ALBEDO = color * (teeth + halo) * strength * pulse * edge;
}
