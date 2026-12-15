@vs vs
layout(binding=0) uniform vs_params {
	vec4 framesize;
	vec4 pad;
};

in vec4 ring;
in vec4 color;
in float transform_index;

struct sr_mat {
	mat2 m;
};
layout(binding=0) readonly buffer sr_lut {
	sr_mat sr[];
};

out vec2 local_pos;
out flat vec2 radii;
out flat vec4 ring_color;

void main() {
	vec2 corner = vec2(float(gl_VertexIndex & 1), float(gl_VertexIndex >> 1));
	float scale = length(sr[int(transform_index)].m[0]);
	radii = ring.zw * scale;
	// Leave room for pixels partially covered by the outer circle.
	local_pos = (2.0 * corner - 1.0) * (radii.x + 1.0);
	vec2 pos = ring.xy + local_pos;
	gl_Position = vec4(pos * framesize.xy + framesize.zw, 0.0, 1.0);
	ring_color = color;
}
@end

@fs fs
in vec2 local_pos;
in flat vec2 radii;
in flat vec4 ring_color;
out vec4 out_color;

// Area of a pixel cut by a tangent to the circle. The projection of the
// pixel onto the normal has a trapezoidal distribution (triangular on a diagonal).
float circle_coverage(float delta, float wide, float narrow) {
	float span = wide + narrow;
	float t = clamp(delta + 0.5 * span, 0.0, span);
	if (t < narrow) {
		return 0.5 * (t / wide) * (t / max(narrow, 1e-6));
	}
	if (t > wide) {
		float tail = span - t;
		return 1.0 - 0.5 * (tail / wide) * (tail / max(narrow, 1e-6));
	}
	return (t - 0.5 * narrow) / wide;
}

void main() {
	vec2 dx = dFdx(local_pos);
	vec2 dy = dFdy(local_pos);
	float distance = length(local_pos);
	vec2 normal = distance > 0.0 ? local_pos / distance : vec2(1.0, 0.0);
	vec2 projected = abs(vec2(dot(normal, dx), dot(normal, dy)));
	float wide = max(max(projected.x, projected.y), 1e-6);
	float narrow = min(projected.x, projected.y);
	float outer = circle_coverage(radii.x - distance, wide, narrow);
	float inner = radii.y > 0.0 ? circle_coverage(radii.y - distance, wide, narrow) : 0.0;
	out_color = vec4(ring_color.rgb, ring_color.a * (outer - inner));
}
@end

@program ring vs fs
