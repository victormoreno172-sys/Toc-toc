shader_type canvas_item;
// Pixel art 3D (técnica de t3ssel8r / Pixelat3D): la escena 3D se dibuja a baja resolución y aquí se le
// limita la paleta (posterizado) y se marcan los bordes con una línea oscura, como en el pixel art a mano.
uniform float niveles = 10.0;
uniform float borde = 0.16;
uniform float fuerza_borde = 0.45;
float lum(vec3 c) { return dot(c, vec3(0.299, 0.587, 0.114)); }
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	vec2 p = TEXTURE_PIXEL_SIZE;
	float l = lum(c.rgb);
	float d = max(max(abs(l - lum(texture(TEXTURE, UV + vec2(p.x, 0.0)).rgb)), abs(l - lum(texture(TEXTURE, UV - vec2(p.x, 0.0)).rgb))),
	              max(abs(l - lum(texture(TEXTURE, UV + vec2(0.0, p.y)).rgb)), abs(l - lum(texture(TEXTURE, UV - vec2(0.0, p.y)).rgb))));
	vec3 q = floor(c.rgb * niveles + 0.5) / niveles;
	// solo oscurece el lado más oscuro del borde, para que la línea sea de un píxel
	float mas_oscuro = step(l, lum(texture(TEXTURE, UV - vec2(p.x, 0.0)).rgb) - 0.001) + step(l, lum(texture(TEXTURE, UV + vec2(0.0, p.y)).rgb) - 0.001);
	if (d > borde && mas_oscuro > 0.0) { q *= (1.0 - fuerza_borde); }
	COLOR = vec4(q, 1.0);
}
