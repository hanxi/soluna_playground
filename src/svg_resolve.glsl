@vs vs
layout(binding=0) uniform vs_params {
	vec4 framesize;
	vec4 pad;
};

in vec3 placement;
in vec4 source_rect;
out vec2 texel;
out flat vec4 bounds;

void main() {
	vec2 corner = vec2(float(gl_VertexIndex & 1), float(gl_VertexIndex >> 1));
	vec2 offset = corner * source_rect.zw;
	vec2 pos = placement.xy + offset / placement.z;
	gl_Position = vec4(pos * framesize.xy + framesize.zw, 0.0, 1.0);
	texel = source_rect.xy + offset;
	bounds = vec4(source_rect.xy, source_rect.xy + source_rect.zw);
}
@end

@fs fs
layout(binding=1) uniform texture2D source_tex;
layout(binding=0) uniform sampler source_sampler;

in vec2 texel;
in flat vec4 bounds;
out vec4 frag_color;

void main() {
	// Integrate a box centred on the destination pixel. Fractional texel
	// weights handle High DPI and subpixel placement without shifting artwork.
	vec2 span = abs(vec2(dFdx(texel.x), dFdy(texel.y)));
	vec2 lower = max(texel - 0.5 * span, bounds.xy);
	vec2 upper = min(texel + 0.5 * span, bounds.zw);
	ivec2 first = ivec2(floor(lower));
	ivec2 end = ivec2(ceil(upper));
	vec4 sum = vec4(0.0);
	for (int y = first.y; y < end.y; ++y) {
		float wy = min(upper.y, float(y + 1)) - max(lower.y, float(y));
		for (int x = first.x; x < end.x; ++x) {
			float wx = min(upper.x, float(x + 1)) - max(lower.x, float(x));
			sum += texelFetch(sampler2D(source_tex, source_sampler), ivec2(x, y), 0) * (wx * wy);
		}
	}
	frag_color = sum / (span.x * span.y);
}
@end

@program svg_resolve vs fs
