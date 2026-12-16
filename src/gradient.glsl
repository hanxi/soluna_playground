@vs vs
layout(binding=0) uniform vs_params {
	vec4 framesize;
	vec2 texsize;
};

struct sr_mat {
	mat2 m;
};
layout(binding=0) readonly buffer sr_lut {
	sr_mat sr[];
};

in vec4 placement;
in vec4 row_u;
in vec4 row_v;
out vec2 mask_uv;
out vec2 grad_pos;
out flat vec2 mode;
out flat vec2 step_uv;

void main() {
	vec2 corner = vec2(float(gl_VertexIndex & 1), float(gl_VertexIndex >> 1));
	vec2 local_pos = corner - 0.5;
	vec2 pos = (local_pos * placement.w) * sr[int(placement.z)].m + placement.xy;
	gl_Position = vec4(pos * framesize.xy + framesize.zw, 0, 1);
	mask_uv = corner * placement.w * texsize;
	vec3 p = vec3(local_pos, 1.0);
	grad_pos = vec2(dot(row_u.xyz, p), dot(row_v.xyz, p));
	mode = vec2(row_u.w, row_v.w);
	step_uv = texsize;
}
@end

@fs fs
layout(binding=1) uniform texture2D mask_tex;
layout(binding=0) uniform sampler smp;
in vec2 mask_uv;
in vec2 grad_pos;
in flat vec2 mode;
in flat vec2 step_uv;
out vec4 frag_color;

float mask_alpha(vec2 uv) {
	// Keep the filter footprint off the ramp, even on tiny thumbnails.
	uv.y = min(uv.y, 1.0 - 1.5 * step_uv.y);
	return texture(sampler2D(mask_tex, smp), uv).a;
}

void main() {
	float t = mode.x > 0.5 ? length(grad_pos) : grad_pos.y;
	if (mode.y > 1.5) {
		t = 1.0 - abs(mod(t, 2.0) - 1.0);
	} else if (mode.y > 0.5) {
		t = fract(t);
	} else {
		t = clamp(t, 0.0, 1.0);
	}
	// The bottom row holds 256 premultiplied samples, outside the mask.
	vec2 ramp_uv = vec2((0.5 + t * 255.0) * step_uv.x, 1.0 - 0.5 * step_uv.y);
	vec4 paint = texture(sampler2D(mask_tex, smp), ramp_uv);
	vec2 dx = dFdx(mask_uv) * 0.25;
	vec2 dy = dFdy(mask_uv) * 0.25;
	float coverage = 0.25 * (mask_alpha(mask_uv - dx - dy) + mask_alpha(mask_uv + dx - dy)
		+ mask_alpha(mask_uv - dx + dy) + mask_alpha(mask_uv + dx + dy));
	frag_color = paint * coverage;
}
@end

@program gradient vs fs
