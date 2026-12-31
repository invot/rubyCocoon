// Only the lifted sticker gets the grey wash. The flat map keeps its original ink colours.
const vec3 FOG_GREY = vec3(0.52);
const float FOG_OPACITY = 0.84;

vec3 fog_wash(vec3 art) {
	return mix(vec3(dot(art, vec3(0.299, 0.587, 0.114))), FOG_GREY, 0.45);
}
