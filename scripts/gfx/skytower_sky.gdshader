shader_type sky;

uniform vec3 horizon : source_color = vec3(0.74, 0.88, 0.94);
uniform vec3 zenith : source_color = vec3(0.20, 0.53, 0.81);
uniform vec3 cloud_sun : source_color = vec3(1.0, 0.98, 0.90);
uniform vec3 cloud_shade : source_color = vec3(0.63, 0.75, 0.84);

float hash2(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float clouds(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	vec2 w = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash2(cell), hash2(cell + vec2(1, 0)), w.x),
		mix(hash2(cell + vec2(0, 1)), hash2(cell + vec2(1, 1)), w.x),
		w.y
	);
}

void sky() {
	float altitude = max(EYEDIR.y, 0.0);
	vec3 air = mix(horizon, zenith, pow(altitude, 0.46));
	vec2 plane = EYEDIR.xz / (altitude + 0.24) * 2.5 + vec2(1.3, 3.7);
	float form = clouds(plane) * 0.65 + clouds(plane * 2.03) * 0.25 + clouds(plane * 4.13) * 0.10;
	float cover = smoothstep(0.47, 0.65, form) * smoothstep(0.005, 0.10, altitude);
	vec3 cotton = mix(cloud_shade, cloud_sun, smoothstep(0.48, 0.67, form));
	COLOR = mix(air, cotton, cover * 0.93);
}
