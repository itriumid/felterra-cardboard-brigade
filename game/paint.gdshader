shader_type spatial;
#include "paint.gdshaderinc"

// Turned up for a moment on whoever was just hit.
uniform float hurt = 0.0;
varying vec3 where;
varying float shine;

void vertex() {
	where = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	Surface surface = surface_of(COLOR.a, UV);
	ALBEDO = mix(painted(COLOR.rgb * surface.shade * room_shade(where)), vec3(1.0), hurt);
	ROUGHNESS = surface.roughness;
	SPECULAR = surface.specular * 0.5;
	shine = surface.specular;
}

void light() {
	float sun = LIGHT_IS_DIRECTIONAL ? sun_at(where) : 1.0;
	float facing = max(dot(NORMAL, LIGHT), 0.0);
	DIFFUSE_LIGHT += facing * ATTENUATION * sun * LIGHT_COLOR / PI;
	float gleam = pow(max(dot(NORMAL, normalize(LIGHT + VIEW)), 0.0), mix(70.0, 4.0, ROUGHNESS));
	SPECULAR_LIGHT += gleam * facing * ATTENUATION * sun * LIGHT_COLOR / PI * shine * mix(1.6, 0.15, ROUGHNESS);
}
