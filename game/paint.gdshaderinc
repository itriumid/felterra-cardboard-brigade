// The models' colors are painted on their corners in linear light. The Compatibility renderer takes
// corner colors for sRGB and darkens them once more, so there it's undone first.
vec3 painted(vec3 corner) {
	if (!OUTPUT_IS_SRGB) {
		return corner;
	}
	return mix(corner * 12.92, 1.055 * pow(max(corner, vec3(0.0)), vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), corner));
}

// What a surface is made of rides in the corner color's alpha, as named in tools/build_models.py. Each
// takes one channel of one small picture: wood grain, scuffs, weave or grit.
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform float grain_strength = 0.5;

struct Surface {
	float shade;
	float roughness;
	float specular;
};

Surface surface_of(float code, vec2 at) {
	int kind = int(code * 10.0 + 0.5);
	// Which channel, how strongly it shows, how rough and how shiny.
	vec4 channel = vec4(0.0, 1.0, 0.0, 0.0);
	vec3 look = vec3(0.22, 0.5, 0.45);
	float finer = 1.0;
	if (kind == 1) { channel = vec4(1.0, 0.0, 0.0, 0.0); look = vec3(0.55, 0.95, 0.12); finer = 1.7; }
	else if (kind == 2) { channel = vec4(1.0, 0.0, 0.0, 0.0); look = vec3(0.95, 0.72, 0.3); }
	else if (kind == 3) { look = vec3(0.6, 0.36, 0.75); }
	else if (kind == 4) { channel = vec4(0.0, 0.0, 1.0, 0.0); look = vec3(0.55, 1.0, 0.08); }
	else if (kind == 5) { channel = vec4(0.0, 0.0, 0.0, 1.0); look = vec3(0.6, 0.92, 0.2); }
	else if (kind == 6) { channel = vec4(0.0, 0.0, 0.0, 1.0); look = vec3(0.3, 0.88, 0.2); }
	float rough = dot(texture(grain, at * finer), channel) - 0.5;
	return Surface(1.0 + rough * look.x * grain_strength * 1.4, clamp(look.y - rough * 0.3, 0.2, 1.0), look.z);
}

// The sun comes in through a window, so it lands where the window lets it and the rest of the room is
// lit by what bounces about. It costs next to nothing and works with shadows off. A window of no size
// lets it in everywhere.
uniform vec2 window_at = vec2(0.0);
uniform vec2 window_size = vec2(0.0);
uniform float window_turn = 0.0;
uniform vec2 window_panes = vec2(1.0);
// How far sideways the light travels for each unit it falls.
uniform vec2 sun_slope = vec2(0.0);
// How much of the sun's light there is outside the window's patch, bounced off the ceiling.
uniform float indoors = 0.32;
// Dark where the floor meets what stands on it; laid over the arena and a little past it.
uniform sampler2D contact : hint_default_white, filter_linear, repeat_disable;
const vec2 ARENA = vec2(40.0, 24.0);
const float CONTACT_PAST = 4.0;

float sun_at(vec3 where) {
	if (window_size.x <= 0.0) {
		return 1.0;
	}
	vec2 from = where.xz + sun_slope * where.y - window_at;
	vec2 across = vec2(cos(window_turn) * from.x + sin(window_turn) * from.y, cos(window_turn) * from.y - sin(window_turn) * from.x) / window_size;
	vec2 inside = smoothstep(vec2(1.0), vec2(0.94), abs(across));
	vec2 pane = abs(fract((across * 0.5 + 0.5) * window_panes) - 0.5) * 2.0;
	vec2 bars = mix(vec2(1.0), smoothstep(vec2(0.99), vec2(0.94), pane), step(vec2(1.5), window_panes));
	return mix(indoors, 1.0, inside.x * inside.y * bars.x * bars.y);
}

// Shade that's always there: under things, and farther from the fight.
vec3 room_shade(vec3 where) {
	if (window_size.x <= 0.0) {
		return vec3(1.0);
	}
	vec2 past = max(max(-where.xz, where.xz - ARENA), vec2(0.0));
	float shade = 1.0 - 0.6 * smoothstep(0.5, 17.0, length(past));
	// High walls go up into the dark.
	shade *= 1.0 - 0.55 * smoothstep(3.0, 12.0, where.y);
	if (where.y < 0.07) {
		shade *= texture(contact, (where.xz + CONTACT_PAST) / (ARENA + 2.0 * CONTACT_PAST)).r;
	}
	return vec3(shade);
}
