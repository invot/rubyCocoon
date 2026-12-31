// The world map's grey overlay for unexplored places, shared so a lifted sticker matches the sheet under it.
const vec3 FOG_GREY = vec3(0.52);
const float FOG_OPACITY = 0.84;

vec3 fog_wash(vec3 art) {
	return mix(vec3(dot(art, vec3(0.299, 0.587, 0.114))), FOG_GREY, 0.45);
}
