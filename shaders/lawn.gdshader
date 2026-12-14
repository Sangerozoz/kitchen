shader_type canvas_item;

uniform vec2 grid_size = vec2(40.0, 40.0);
uniform vec2 field_size = vec2(640.0, 640.0);
uniform vec2 world_origin = vec2(0.0, 0.0);
uniform float fever_strength : hint_range(0.0, 1.0) = 0.0;
uniform int yard_theme = 0;
uniform bool meadow_cards = false;
uniform bool meadow_web = false;
uniform bool web_fast = false;
uniform sampler2D meadow_web_tile : source_color, filter_linear, repeat_enable;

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

vec2 meadow_strand(vec2 p, vec2 direction, float span, float arc, float width) {
	vec2 normal = vec2(-direction.y, direction.x);
	float along = dot(p, direction);
	float s = clamp(along / span, 0.0, 1.0);
	float center = -arc * 4.0 * s * (1.0 - s);
	float tangent = 4.0 * arc / span * (1.0 - 2.0 * s);
	float distance = abs(dot(p, normal) - center) * inversesqrt(1.0 + tangent * tangent);
	float radius = width * mix(0.91, 0.24, s * s);
	float coverage = 1.0 - smoothstep(radius - 0.58, radius + 0.58, distance);
	coverage *= smoothstep(-0.4, span * 0.24, along) * (1.0 - smoothstep(span * 0.79, span + 0.5, along));
	return vec2(coverage, s);
}

// Surrounding roots may contribute strands. Roots stay fixed while their tips turn with the wind.
vec2 meadow_canopy(vec2 world_px, float t) {
	const vec2 cell = vec2(12.0, 13.0);
	vec2 grid = world_px / cell;
	vec2 first = floor(grid);
	vec2 local = fract(grid) * cell;
	vec2 result = vec2(0.0);
	for (int row = 0; row < 3; row++) {
		for (int column = -2; column <= 0; column++) {
			vec2 offset = vec2(float(column), float(row));
			vec2 id = first + offset;
			vec2 random = hash22(id + 47.3);
			vec2 root = vec2(2.0, 2.0) + random * vec2(8.0, 9.0);
			vec2 p = local - offset * cell - root;
			if (p.x < -1.4 || p.x > 24.0 || p.y < -25.0 || p.y > 1.2) {
				continue;
			}
			vec2 root_world = id * cell + root;
			float swell = sin(dot(root_world, vec2(0.023, 0.014)) - t * 2.05);
			float gust = sin(dot(root_world, vec2(0.013, -0.018)) - t * 1.16);
			float wind = swell * 0.69 + gust * 0.31;
			float slope = mix(0.39, 0.84, random.x) - wind * 0.31;
			float span = mix(13.0, 23.0, random.y);
			float arch = span * mix(0.16, 0.24, random.x) + wind * 1.1;
			vec2 main_leaf = meadow_strand(p, normalize(vec2(1.0, -slope)), span, arch, mix(1.05, 1.45, random.x));
			vec2 side_leaf = meadow_strand(p - vec2(1.4, 0.1), normalize(vec2(1.0, -slope * 0.68)), span * 0.74, arch * 0.68, 0.96);
			float coverage = max(main_leaf.x, side_leaf.x * 0.78);
			float side_weight = side_leaf.x * 0.78;
			float progress = (main_leaf.x * main_leaf.y + side_weight * side_leaf.y) / max(main_leaf.x + side_weight, 0.001);
			float shade = mix(0.31, 0.88, smoothstep(0.08, 0.70, progress));
			result.y = mix(result.y, shade, coverage / max(mix(result.x, 1.0, coverage), 0.001));
			result.x = mix(result.x, 1.0, coverage);
		}
	}
	return result;
}

vec3 meadow_short_grass(vec2 world_px, float sunlight) {
	float sweep = sin(dot(world_px, vec2(0.10, 0.036)));
	vec2 grain = world_px / vec2(5.0, 6.0);
	float seed = hash21(floor(grain));
	vec2 p = fract(grain) - 0.5 - vec2(seed - 0.5, 0.0) * 0.55;
	float stubble = (1.0 - smoothstep(0.025, 0.19, length(p * vec2(1.0, 0.64)))) * step(0.57, seed);
	return vec3(0.61, 0.82, 0.32) + sunlight * vec3(0.36, 0.52, 0.29)
		+ sweep * vec3(0.012, 0.010, 0.008) - stubble * vec3(0.055, 0.045, 0.023);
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
	bool meadow = yard_theme == 0;

	vec3 col;

	if (mowed > 0.98) {
		// === FRESHLY MOWED LAWN: Crisp sunlit stadium stripes + micro-cut flecks + 2.5D edge AO ===
		float diag = (world_px.x * 0.94 + world_px.y * 0.34) / 30.0;
		float stripe_wave = smoothstep(0.46, 0.54, fract(diag));
		vec3 mowed_col = mix(mowed_a, mowed_b, stripe_wave) + sun_boost * vec3(0.9, 1.0, 0.35);

		// Subtle crisp trimmed-blade grain + occasional bright clover speck
		float fine_n = hash21(floor(mod(world_px, 256.0) * 0.5));
		mowed_col += (fine_n - 0.5) * 0.032;
		if (meadow) {
			mowed_col = meadow_short_grass(world_px, sun_boost);
		}

		// Soft 2.5D drop shadow cast southward onto mowed turf by adjacent tall grass!
		float north_r = texture(TEXTURE, clamp(UV - vec2(0.0, px_step.y * 0.72), vec2(0.0), vec2(1.0))).r;
		float total_ao;
		if (web_fast) {
			total_ao = 1.0 - smoothstep(0.32, 0.65, north_r);
		} else {
			float north_far = texture(TEXTURE, clamp(UV - vec2(0.0, px_step.y * 1.15), vec2(0.0), vec2(1.0))).r;
			float edge_shadow = (1.0 - smoothstep(0.32, 0.65, north_r)) * 0.72
							  + (1.0 - smoothstep(0.32, 0.65, north_far)) * 0.28;
			// Subtle lateral AO from left/right tall walls
			float side_r = min(
				texture(TEXTURE, clamp(UV - vec2(px_step.x * 0.55, 0.0), vec2(0.0), vec2(1.0))).r,
				texture(TEXTURE, clamp(UV + vec2(px_step.x * 0.55, 0.0), vec2(0.0), vec2(1.0))).r
			);
			float side_shadow = (1.0 - smoothstep(0.32, 0.65, side_r)) * 0.35;
			total_ao = clamp(edge_shadow + side_shadow, 0.0, 1.0);
		}
		col = mix(mowed_col, mowed_col * vec3(0.68, 0.78, 0.62), total_ao * 0.42);
	} else {
		// === LUSH UNMOWED MEADOW: Layered swaying cartoon grass tufts + wild micro-blossoms ===
		float meadow_var = value_noise(world_px * 0.022);
		vec3 base_bed = mix(tall_deep, tall_mid, smoothstep(0.22, 0.78, meadow_var));
		base_bed += vec3(sun_boost * 0.65, sun_boost * 0.9, sun_boost * 0.25);

		vec3 tuft1;
		if (meadow_cards || meadow_web) {
			base_bed = vec3(0.33, 0.51, 0.21) + sun_boost * 0.20;
			tuft1 = vec3(0.0);
		} else if (meadow) {
			base_bed = vec3(0.32, 0.53, 0.22) + sun_boost * 0.13;
			tuft1 = vec3(meadow_canopy(world_px, t), 0.0);
			tall_blade = vec3(0.24, 0.44, 0.19);
			tall_tip = vec3(0.50, 0.71, 0.32);
		} else {
			tuft1 = grass_tuft_layer(world_px, 24.0, 0.0, t);
		}
		vec3 tall_col = base_bed * (1.0 - tuft1.z * 0.24);
		vec3 t1_col = mix(tall_blade, tall_tip, smoothstep(0.18, 0.94, tuft1.y));
		tall_col = mix(tall_col, t1_col, tuft1.x * 0.90);
		if (meadow_web) {
			float breeze = sin(dot(world_px, vec2(0.017, 0.012)) - t * 2.0);
			vec2 tile_uv = (world_px + vec2(breeze * 1.6, 0.0)) / 256.0;
			vec4 leaves = texture(meadow_web_tile, tile_uv);
			tall_col = mix(tall_col, leaves.rgb + sun_boost * 0.16, leaves.a);
		}
		// Lightweight built-in 2x Reward Patch golden/pink blossom glow on Web (zero MultiMesh overdraw!)
		if (web_fast && state.g > 0.25) {
			float is_pink = step(0.75, state.g);
			vec3 rew_tint = mix(vec3(1.0, 0.84, 0.22), vec3(1.0, 0.52, 0.76), is_pink);
			float pulse_g = 0.5 + 0.5 * sin(t * 3.4 + world_px.x * 0.04 + world_px.y * 0.03);
			tall_col = mix(tall_col, rew_tint * 0.96, 0.24 + 0.10 * pulse_g);
			vec2 rc = floor(world_px / 18.0);
			vec2 rg = fract(world_px / 18.0) - 0.5;
			vec2 rr = hash22(rc + 31.7);
			if (rr.x > 0.32) {
				float d = length(rg - (rr - 0.5) * 0.42);
				float bud = smoothstep(0.24, 0.07, d);
				float core = smoothstep(0.09, 0.03, d);
				tall_col = mix(tall_col, rew_tint, bud * 0.92);
				tall_col = mix(tall_col, vec3(1.0, 0.98, 0.82), core * (0.75 + 0.25 * pulse_g));
			}
		}


		// Cute scattered tiny wild meadow blossoms (only on normal tall grass, mowed cleanly away!)
		vec2 f_cell = floor(world_px / 44.0);
		vec2 f_gv = fract(world_px / 44.0) - 0.5;
		vec2 f_rnd = hash22(f_cell + 93.1);
		if (!meadow && f_rnd.x > 0.68) {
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


		// Crisp 2.5D sunlit rim highlight along the bottom lip of tall grass bordering mowed turf!
		float south_r = texture(TEXTURE, clamp(UV + vec2(0.0, px_step.y * 0.65), vec2(0.0), vec2(1.0))).r;
		float cut_rim = smoothstep(0.32, 0.70, south_r) * (1.0 - mowed);
		tall_col += (meadow ? vec3(0.065, 0.089, 0.034) : vec3(0.14, 0.19, 0.05)) * cut_rim;

		// Blend cleanly across the tufted razor-crisp cut boundary
		if (mowed > 0.01) {
			float diag = (world_px.x * 0.94 + world_px.y * 0.34) / 30.0;
			float stripe_wave = smoothstep(0.46, 0.54, fract(diag));
			vec3 mowed_col = mix(mowed_a, mowed_b, stripe_wave);
			mowed_col += vec3(sun_boost * 0.9, sun_boost, sun_boost * 0.35);
			if (meadow) {
				mowed_col = meadow_short_grass(world_px, sun_boost);
			}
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
