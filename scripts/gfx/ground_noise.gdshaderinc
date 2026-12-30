// Value noise from a lattice made once on the CPU (ground_bake.gd lattice()): a whole-number hash of each cell, cells
// from -128 up, far enough to cover the map, wrapping. One texture read, and no integer arithmetic in the shader: the Adreno 618's compiler
// fails on the hash's 32-bit multiplies in a large shader ("PSEUDOIMUL32 must not be seen here").
uniform sampler2D noise_lattice : filter_linear, repeat_enable;

float vnoise(vec2 p) {
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	// (the filtering between four cells' texels is the noise's own blend)
	return textureLod(noise_lattice, (floor(p) + f + 128.5) / vec2(textureSize(noise_lattice, 0)), 0.0).r;
}
