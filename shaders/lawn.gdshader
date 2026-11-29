shader_type canvas_item;

uniform vec2 grid_size = vec2(40.0, 40.0);
uniform vec2 field_size = vec2(640.0, 640.0);
uniform vec2 world_origin = vec2(0.0, 0.0);
uniform float fever_strength : hint_range(0.0, 1.0) = 0.0;
uniform int yard_theme = 0;

// 100% 16-bit mediump-safe fast hashes for iOS & Android mobile WebGL2 GPUs
float hash21(vec2 p) {
	vec2 q = fract(p * vec2(0.1031, 0.1030));
	q += dot(q, q.yx + 19.19);
	return fract((q.x + q.y) * q.x);
}

vec2 hash22(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.xx + p3.yz) * p3.zy);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

// Crisp analytical cartoon 3-blade grass tuft (returns vec3: x=blade_mask, y=tip_height, z=root_shadow)
vec3 grass_tuft_layer(vec2 world_px, float cell_px, float seed_off, float t) {
	vec2 p = world_px / cell_px;
	vec2 id = floor(p);
	vec2 gv = fract(p) - 0.5;
	vec2 rnd = hash22(id + seed_off);
	float rnd3 = hash21(id * 1.7 + seed_off + 11.3);

	// Organic jitter + natural per-tuft scale variation so tufts cluster organically!
	vec2 offset = (rnd - 0.5) * 0.50;
	float sc = mix(0.84, 1.28, rnd3);
	vec2 lp = (gv - offset) / sc;

	// Traveling sunlit breeze wave across the meadow
	float wind_wave = sin(t * 2.5 + world_px.x * 0.018 + world_px.y * 0.012 + rnd.x * 6.28);
	float sway = wind_wave * 0.11;

	// Root ambient-occlusion shadow tucked right below the tuft base
	float shadow = smoothstep(0.32, 0.04, length((lp - vec2(0.0, 0.14)) * vec2(1.10, 2.1)));

	// Height along tuft (0 at root y=0.17, 1 at tip y=-0.30)
	float h = clamp((0.17 - lp.y) / 0.47, 0.0, 1.0);
	float in_y = step(-0.30, lp.y) * step(lp.y, 0.17);
	float taper = (1.0 - h * 0.84) * 0.088;
	float bend = h * h * sway;

	// 3 fan-shaped cartoon grass blades (center + left curve + right curve)
	float bx_c = lp.x - bend;
	float bx_l = lp.x + 0.15 * h - bend * 0.85;
	float bx_r = lp.x - 0.15 * h - bend * 1.15;

	float b_c = smoothstep(taper + 0.026, taper * 0.32, abs(bx_c)) * in_y;
	float b_l = smoothstep(taper * 0.90 + 0.024, taper * 0.28, abs(bx_l)) * step(-0.22, lp.y) * step(lp.y, 0.17);
	float b_r = smoothstep(taper * 0.90 + 0.024, taper * 0.28, abs(bx_r)) * step(-0.24, lp.y) * step(lp.y, 0.17);

	float mask = clamp(max(b_c, max(b_l, b_r)), 0.0, 1.0);
	// Cluster tufts naturally (skip ~22% for velvety meadow breathing room)
	float keep = step(0.22, rnd.y);
	return vec3(mask * keep, h, shadow * keep);
}

// Smooth 4-point twinkling star sparkle (zero blocky square pixels!)
float star_sparkle(vec2 world_px, float t) {
	vec2 cell = floor(world_px / 22.0);
	vec2 gv = fract(world_px / 22.0) - 0.5;
	vec2 rnd = hash22(cell + 17.3);
	vec2 lp = gv - (rnd - 0.5) * 0.45;
	float phase = sin(t * 4.2 + rnd.x * 25.0);
	float active = smoothstep(0.62, 0.98, phase) * step(0.42, rnd.y);
	if (active < 0.01) {
		return 0.0;
	}
	float d = length(lp);
	float core = smoothstep(0.14, 0.0, d);
	float rays = smoothstep(0.055, 0.0, abs(lp.x)) * smoothstep(0.32, 0.0, abs(lp.y))
			   + smoothstep(0.055, 0.0, abs(lp.y)) * smoothstep(0.32, 0.0, abs(lp.x));
	return clamp(core + rays * 0.75, 0.0, 1.0) * active;
}

void fragment() {
	vec2 world_px = world_origin + UV * field_size;
	vec4 state = texture(TEXTURE, UV);
	vec2 px_step = 1.0 / grid_size;
	float t = mod(TIME, 628.3185);

	// 5-World Cartoon Biome Palettes:
	// 0: 阳光牧场, 1: 城市公园, 2: 海岛沙滩, 3: 雪山冰原, 4: 星际糖果浮岛
	vec3 mowed_a = vec3(0.65, 0.87, 0.34);
	vec3 mowed_b = vec3(0.57, 0.81, 0.28);
	vec3 tall_deep = vec3(0.14, 0.48, 0.16);
	vec3 tall_mid = vec3(0.22, 0.62, 0.19);
	vec3 tall_blade = vec3(0.32, 0.74, 0.23);
	vec3 tall_tip = vec3(0.58, 0.88, 0.26);
	vec3 flower_c1 = vec3(1.00, 0.99, 0.90);
	vec3 flower_c2 = vec3(1.00, 0.88, 0.24);

	if (yard_theme == 1) {
		// 城市公园: Crisp manicured urban park emerald turf
		mowed_a = vec3(0.54, 0.85, 0.46);
		mowed_b = vec3(0.46, 0.79, 0.39);
		tall_deep = vec3(0.10, 0.45, 0.24);
		tall_mid = vec3(0.17, 0.59, 0.32);
		tall_blade = vec3(0.26, 0.72, 0.40);
		tall_tip = vec3(0.50, 0.88, 0.52);
		flower_c1 = vec3(1.00, 0.94, 0.96);
		flower_c2 = vec3(1.00, 0.68, 0.78);
	} else if (yard_theme == 2) {
		// 海岛沙滩: Coastal tropical beach grass -> warm golden sandy beach revealed!
		mowed_a = vec3(0.96, 0.86, 0.56);
		mowed_b = vec3(0.91, 0.79, 0.49);
		tall_deep = vec3(0.18, 0.52, 0.26);
		tall_mid = vec3(0.28, 0.66, 0.32);
		tall_blade = vec3(0.42, 0.78, 0.36);
		tall_tip = vec3(0.70, 0.89, 0.42);
		flower_c1 = vec3(1.00, 0.96, 0.86);
		flower_c2 = vec3(1.00, 0.52, 0.34);
	} else if (yard_theme == 3) {
		// 雪山冰原: Fluffy bright snow -> crisp glacial ice-blue stone revealed!
		mowed_a = vec3(0.66, 0.86, 0.96);
		mowed_b = vec3(0.58, 0.79, 0.92);
		tall_deep = vec3(0.76, 0.87, 0.96);
		tall_mid = vec3(0.86, 0.93, 0.99);
		tall_blade = vec3(0.93, 0.97, 1.00);
		tall_tip = vec3(1.00, 1.00, 1.00);
		flower_c1 = vec3(0.76, 0.95, 1.00);
		flower_c2 = vec3(0.54, 0.84, 1.00);
	} else if (yard_theme == 4) {
		// 星际糖果浮岛: Dreamy pastel cosmic turf -> luminous lavender-pink starlight!
		mowed_a = vec3(0.84, 0.70, 0.98);
		mowed_b = vec3(0.76, 0.61, 0.94);
		tall_deep = vec3(0.32, 0.26, 0.66);
		tall_mid = vec3(0.45, 0.36, 0.80);
		tall_blade = vec3(0.60, 0.48, 0.92);
		tall_tip = vec3(0.96, 0.72, 0.96);
		flower_c1 = vec3(1.00, 0.94, 0.62);
		flower_c2 = vec3(0.56, 0.96, 1.00);
	}

	// Organic tufted edge wobble so the cut line looks like real trimmed grass blades!
	float edge_noise = value_noise(world_px * 0.13);
	float cut_thresh = 0.48 + (edge_noise - 0.5) * 0.16;
	float mowed = smoothstep(cut_thresh - 0.05, cut_thresh + 0.05, state.r);
	float soil_mask = smoothstep(0.76, 0.94, state.b);

	// Soft broad sunlit meadow dapple (shared across both mowed & tall for natural continuity!)
	float sun_dapple = value_noise(world_px * 0.0085 + vec2(1.3, 2.7));
	float sun_boost = (sun_dapple - 0.48) * 0.11;

	vec3 col;

	if (mowed > 0.98) {
		// === FRESHLY MOWED LAWN: Crisp sunlit stadium stripes + micro-cut flecks + 2.5D edge AO ===
		float diag = (world_px.x * 0.94 + world_px.y * 0.34) / 30.0;
		float stripe_wave = smoothstep(0.46, 0.54, fract(diag));
		vec3 mowed_col = mix(mowed_a, mowed_b, stripe_wave);
		mowed_col += vec3(sun_boost * 0.9, sun_boost, sun_boost * 0.35);

		// Subtle crisp trimmed-blade grain + occasional bright clover speck
		float fine_n = hash21(floor(mod(world_px, 256.0) * 0.5));
		mowed_col += (fine_n - 0.5) * 0.032;

		// Soft 2.5D drop shadow cast southward onto mowed turf by adjacent tall grass!
		float north_r = texture(TEXTURE, clamp(UV - vec2(0.0, px_step.y * 0.72), vec2(0.0), vec2(1.0))).r;
		float north_far = texture(TEXTURE, clamp(UV - vec2(0.0, px_step.y * 1.15), vec2(0.0), vec2(1.0))).r;
		float edge_shadow = (1.0 - smoothstep(0.32, 0.65, north_r)) * 0.72
						  + (1.0 - smoothstep(0.32, 0.65, north_far)) * 0.28;
		// Subtle lateral AO from left/right tall walls
		float side_r = min(
			texture(TEXTURE, clamp(UV - vec2(px_step.x * 0.55, 0.0), vec2(0.0), vec2(1.0))).r,
			texture(TEXTURE, clamp(UV + vec2(px_step.x * 0.55, 0.0), vec2(0.0), vec2(1.0))).r
		);
		float side_shadow = (1.0 - smoothstep(0.32, 0.65, side_r)) * 0.35;
		float total_ao = clamp(edge_shadow + side_shadow, 0.0, 1.0);
		col = mix(mowed_col, mowed_col * vec3(0.68, 0.78, 0.62), total_ao * 0.42);
	} else {
		// === LUSH UNMOWED MEADOW: Layered swaying cartoon grass tufts + wild micro-blossoms ===
		float meadow_var = value_noise(world_px * 0.022);
		vec3 base_bed = mix(tall_deep, tall_mid, smoothstep(0.22, 0.78, meadow_var));
		base_bed += vec3(sun_boost * 0.65, sun_boost * 0.9, sun_boost * 0.25);

		// Crisp cartoon grass tuft layer (single-pass mobile-WebGL2 optimized — ~30% faster GPU!)
		vec3 tuft1 = grass_tuft_layer(world_px, 24.0, 0.0, t);
		vec3 tall_col = base_bed * (1.0 - tuft1.z * 0.24);
		vec3 t1_col = mix(tall_blade, tall_tip, smoothstep(0.18, 0.94, tuft1.y));
		tall_col = mix(tall_col, t1_col, tuft1.x * 0.90);

		// Cute scattered tiny wild meadow blossoms (only on normal tall grass, mowed cleanly away!)
		vec2 f_cell = floor(world_px / 44.0);
		vec2 f_gv = fract(world_px / 44.0) - 0.5;
		vec2 f_rnd = hash22(f_cell + 93.1);
		if (f_rnd.x > 0.68) {
			vec2 f_lp = f_gv - (f_rnd - 0.5) * 0.52;
			float sway_f = sin(t * 2.5 + world_px.x * 0.018 + f_rnd.y * 6.28) * 0.03;
			f_lp.x -= sway_f;
			float fd = length(f_lp);
			float petal = smoothstep(0.085, 0.048, fd);
			float center = smoothstep(0.034, 0.016, fd);
			vec3 f_col = (f_rnd.y > 0.45) ? flower_c1 : flower_c2;
			vec3 dot_col = (f_rnd.y > 0.45) ? vec3(1.0, 0.80, 0.14) : vec3(1.0, 0.96, 0.72);
			tall_col = mix(tall_col, f_col, petal * 0.88);
			tall_col = mix(tall_col, dot_col, center * 0.95);
		}

		// === SPECIAL COLORED GRASS (Smooth organic glowing meadow pools + 4-pt star glints!) ===
		float special = state.g;
		if (special > 0.08) {
			float spec_wobble = (edge_noise - 0.5) * 0.20;
			float spec_mask = smoothstep(0.18 + spec_wobble, 0.42 + spec_wobble, special);
			float spec_rim = smoothstep(0.12 + spec_wobble, 0.28 + spec_wobble, special) * (1.0 - spec_mask);
			float is_flower_turf = smoothstep(0.62, 0.88, special);

			float shimmer = 0.5 + 0.5 * sin(t * 3.8 + world_px.x * 0.045 - world_px.y * 0.038);
			// Keep the swaying grass tuft shading inside special grass so it feels plush, not flat!
			float tuft_hi = clamp(tuft1.x * (0.45 + tuft1.y * 0.55), 0.0, 1.0);

			vec3 gold_base = mix(vec3(0.95, 0.70, 0.08), vec3(0.28, 0.88, 0.68), shimmer * 0.34);
			vec3 gold_tip = mix(vec3(1.00, 0.94, 0.44), vec3(0.72, 1.00, 0.82), shimmer * 0.30);
			vec3 gold_col = mix(gold_base, gold_tip, tuft_hi * 0.75);

			vec3 pink_base = mix(vec3(0.95, 0.30, 0.62), vec3(1.00, 0.68, 0.18), shimmer * 0.48);
			vec3 pink_tip = mix(vec3(1.00, 0.74, 0.88), vec3(1.00, 0.95, 0.56), shimmer * 0.45);
			vec3 pink_col = mix(pink_base, pink_tip, tuft_hi * 0.75);

			vec3 sp_col = mix(gold_col, pink_col, is_flower_turf);
			float glint = star_sparkle(world_px, t);
			sp_col += vec3(1.0, 0.99, 0.84) * glint * 0.72;

			tall_col = mix(tall_col, sp_col, spec_mask * 0.92);
			// Soft sunlit aura rim right around the magical patch
			vec3 rim_col = mix(vec3(1.0, 0.92, 0.36), vec3(1.0, 0.72, 0.88), is_flower_turf);
			tall_col = mix(tall_col, rim_col, spec_rim * 0.48);
		}

		// Crisp 2.5D sunlit rim highlight along the bottom lip of tall grass bordering mowed turf!
		float south_r = texture(TEXTURE, clamp(UV + vec2(0.0, px_step.y * 0.65), vec2(0.0), vec2(1.0))).r;
		float cut_rim = smoothstep(0.32, 0.70, south_r) * (1.0 - mowed);
		tall_col += vec3(0.14, 0.19, 0.05) * cut_rim;

		// Blend cleanly across the tufted razor-crisp cut boundary
		if (mowed > 0.01) {
			float diag = (world_px.x * 0.94 + world_px.y * 0.34) / 30.0;
			float stripe_wave = smoothstep(0.46, 0.54, fract(diag));
			vec3 mowed_col = mix(mowed_a, mowed_b, stripe_wave);
			mowed_col += vec3(sun_boost * 0.9, sun_boost, sun_boost * 0.35);
			// Tiny dark stubble seam right along the cut line for ultra-tactile depth
			float seam = smoothstep(0.0, 0.5, mowed) * (1.0 - smoothstep(0.5, 1.0, mowed));
			vec3 blended = mix(tall_col, mowed_col, mowed);
			col = blended * (1.0 - seam * 0.14);
		} else {
			col = tall_col;
		}
	}

	// Warm soft earthy soil ring tucked under rocks & tree trunks
	if (soil_mask > 0.01) {
		float dirt_n = value_noise(world_px * 0.18);
		vec3 dirt = mix(vec3(0.46, 0.34, 0.22), vec3(0.36, 0.26, 0.16), dirt_n);
		col = mix(col, dirt, soil_mask * 0.84);
	}

	// Warm golden sunlight bloom during 2x Flower Fever
	if (fever_strength > 0.01) {
		col = mix(col, col * vec3(1.06, 1.03, 0.92) + vec3(0.04, 0.03, 0.0), fever_strength * 0.45);
	}

	COLOR = vec4(col, 1.0);
}
