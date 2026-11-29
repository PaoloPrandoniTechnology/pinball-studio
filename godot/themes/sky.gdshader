shader_type sky;

// Si vede la città notturna; nei riflessi si aggiungono le luci di uno studio, che fanno brillare cromature e pallina.
uniform sampler2D city : filter_linear, repeat_enable;
uniform sampler2D studio : filter_linear, repeat_enable;
uniform float city_energy = 0.55;
uniform float studio_energy = 0.3;

void sky() {
	vec3 colour = texture(city, SKY_COORDS).rgb * city_energy;
	if (AT_CUBEMAP_PASS) {
		colour += texture(studio, SKY_COORDS).rgb * studio_energy;
	}
	COLOR = colour;
}
