shader_type canvas_item;
// Ganti warna baju (area putih di masker) ke hue tujuan, tetap mempertahankan bayangan & garis.
uniform sampler2D mask : filter_linear_mipmap;
uniform float hue = 0.0;
uniform float sat_mul = 1.0;
uniform float val_mul = 1.0;

vec3 rgb2hsv(vec3 c) {
	vec4 K = vec4(0.0, -1.0 / 3.0, 2.0 / 3.0, -1.0);
	vec4 p = mix(vec4(c.bg, K.wz), vec4(c.gb, K.xy), step(c.b, c.g));
	vec4 q = mix(vec4(p.xyw, c.r), vec4(c.r, p.yzx), step(p.x, c.r));
	float d = q.x - min(q.w, q.y);
	return vec3(abs(q.z + (q.w - q.y) / (6.0 * d + 1e-10)), d / (q.x + 1e-10), q.x);
}
vec3 hsv2rgb(vec3 c) {
	vec3 p = abs(fract(c.xxx + vec3(1.0, 2.0 / 3.0, 1.0 / 3.0)) * 6.0 - 3.0);
	return c.z * mix(vec3(1.0), clamp(p - 1.0, 0.0, 1.0), c.y);
}
void fragment() {
	vec4 col = texture(TEXTURE, UV);
	float m = texture(mask, UV).r;
	vec3 h = rgb2hsv(col.rgb);
	vec3 n = hsv2rgb(vec3(hue, clamp(max(h.y, 0.35) * sat_mul, 0.0, 1.0), clamp(h.z * val_mul, 0.0, 1.0)));
	COLOR = vec4(mix(col.rgb, n, m), col.a) * COLOR;
}
