shader_type spatial;
#include "paint.gdshaderinc"
// One rat of many. INSTANCE_CUSTOM carries how far it has walked, how hard it's walking, and how
// lately it was hurt.
uniform float hurt_flash = 0.75;
varying float hurt;
varying vec3 where;
varying float shine;

void vertex() {
	float corner = sign(VERTEX.x + 0.02) * sign(VERTEX.z);
	float leg = clamp((0.2 - VERTEX.y) / 0.2, 0.0, 1.0) * step(VERTEX.y, 0.21) * step(0.03, abs(VERTEX.z));
	VERTEX.x += sin(INSTANCE_CUSTOM.x + corner * 1.57) * 0.14 * leg * INSTANCE_CUSTOM.y;
	VERTEX.y += abs(sin(INSTANCE_CUSTOM.x)) * 0.05 * INSTANCE_CUSTOM.y * (1.0 - leg);
	hurt = INSTANCE_CUSTOM.z;
	where = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	Surface surface = surface_of(COLOR.a, UV);
	ALBEDO = mix(painted(COLOR.rgb * surface.shade * room_shade(where)), vec3(1.0), hurt * hurt_flash);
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
