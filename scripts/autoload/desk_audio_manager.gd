class_name DeskAudioManager
extends Node
## Sintetizador procedural de audio foley en memoria (PCM 16-bit WAV) sin archivos externos.

const MIX_RATE: int = 44100
const POOL_SIZE: int = 8
const TEAR_COOLDOWN_MS: int = 45
const FOOTSTEP_COOLDOWN_MS: int = 210
const CHASE_STEPS: Array[float] = [1.0, 1.25, 1.5, 2.0, 2.5, 3.0, 4.0]
const CLIP_SPECS: Dictionary = {
	"lamp_click": [0.045, 1650.0],
	"card_hover": [0.040, 1200.0],
	"card_flip": [0.095, 320.0],
	"foil_grain": [0.055, 2400.0],
	"pack_pop": [0.130, 520.0],
	"card_slide": [0.090, 340.0],
	"sleeve_soft": [0.120, 950.0],
	"toploader_click": [0.080, 1080.0],
	"slab_seal": [0.145, 210.0],
	"gem_mint_chime": [0.460, 523.25],
	"shelf_place": [0.105, 145.0],
	"footstep_wood": [0.075, 135.0],
	"footstep_rug": [0.080, 95.0],
	"crouch_cloth": [0.085, 220.0],
	"binder_page": [0.085, 290.0],
	"cash_register": [0.280, 1318.5],
	"parcel_tape": [0.145, 980.0],
	"ui_tick": [0.030, 1450.0],
	"day_chime": [0.340, 440.0],
	"error_buzz": [0.160, 155.0],
	"milestone_fanfare": [0.520, 587.33],
	"uv_hum": [0.145, 185.0],
	"slab_crack": [0.170, 1280.0],
	"cloth_wipe": [0.150, 440.0],
	"phone_scan": [0.180, 1760.0],
	"chase_reveal": [1.100, 523.25],
}

var _clips: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _next_player_idx: int = 0
var _last_tear_ms: int = 0
var _last_hover_ms: int = 0
var _last_step_ms: int = 0


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		return

	# Síntesis perezosa en play_clip() para arranque instantáneo sin bloquear el hilo principal con >200k muestras.
	for i: int in range(POOL_SIZE):
		var player: AudioStreamPlayer = AudioStreamPlayer.new()
		player.name = "FoleyPlayer_%d" % i
		player.volume_db = -8.0
		add_child(player)
		_players.append(player)


static func synthesize_clip(kind: String, duration_sec: float = 0.08, freq_hz: float = 440.0) -> AudioStreamWAV:
	var sample_count: int = maxi(16, int(round(duration_sec * float(MIX_RATE))))
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(sample_count * 2)

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = absi(kind.hash()) ^ 0x4F2A19

	var lp_state: float = 0.0
	var prev_noise: float = 0.0
	var needs_noise: bool = (
		kind != "gem_mint_chime"
		and kind != "cash_register"
		and kind != "day_chime"
		and kind != "error_buzz"
		and kind != "milestone_fanfare"
		and kind != "phone_scan"
	)
	var chime_freqs: Array[float] = [freq_hz, freq_hz * 1.25, freq_hz * 1.5, freq_hz * 2.0]
	var milestone_freqs: Array[float] = [freq_hz, freq_hz * 1.25, freq_hz * 1.5, freq_hz * 2.0, freq_hz * 2.5]
	var chase_freqs: Array[float] = []
	if kind == "chase_reveal":
		for step_m: float in CHASE_STEPS:
			chase_freqs.append(freq_hz * step_m)
	var fade_samples: float = minf(float(sample_count) * 0.2, 0.012 * float(MIX_RATE))

	for i: int in range(sample_count):
		var t: float = float(i) / float(MIX_RATE)
		var norm: float = float(i) / float(sample_count)
		var white: float = 0.0
		var hp_noise: float = 0.0
		if needs_noise:
			white = rng.randf_range(-1.0, 1.0)
			hp_noise = white - prev_noise * 0.85
			prev_noise = white

		var sample: float = 0.0
		match kind:
			"lamp_click":
				var env_c: float = exp(-norm * 14.0)
				sample = (sin(TAU * freq_hz * t) * 0.55 + sin(TAU * 420.0 * t) * 0.35 + hp_noise * 0.35) * env_c
			"card_hover":
				var env_h: float = sin(norm * PI) * exp(-norm * 3.5)
				lp_state = lerpf(lp_state, hp_noise, 0.25)
				sample = lp_state * 0.38 * env_h
			"card_flip":
				var env_f: float = exp(-norm * 7.5)
				var f_avg_flip: float = freq_hz + 0.5 * (freq_hz * 1.65 - freq_hz) * norm
				sample = (sin(TAU * f_avg_flip * t) * 0.30 + hp_noise * 0.45) * env_f
			"foil_grain":
				var env_g: float = exp(-norm * 10.5)
				var fm: float = sin(TAU * 680.0 * t) * 2.2
				sample = (sin(TAU * freq_hz * t + fm) * 0.35 + hp_noise * 0.65) * env_g
			"pack_pop":
				var env_p: float = exp(-norm * 6.5)
				var crackle: float = sin(TAU * (freq_hz + hp_noise * 320.0) * t)
				sample = (crackle * 0.45 + hp_noise * 0.55) * env_p
			"card_slide":
				var env_s: float = sin(norm * PI) * exp(-norm * 2.8)
				lp_state = lerpf(lp_state, hp_noise, 0.18)
				sample = (lp_state * 0.55 + sin(TAU * freq_hz * t) * 0.18 * exp(-norm * 9.0)) * env_s
			"sleeve_soft":
				var env_sl: float = sin(norm * PI) * 0.85
				lp_state = lerpf(lp_state, hp_noise, 0.14)
				sample = lp_state * 0.45 * env_sl
			"toploader_click":
				var env_tc: float = exp(-norm * 11.0)
				var bounce: float = exp(-absf(norm - 0.38) * 26.0) * 0.45
				sample = (sin(TAU * freq_hz * t) * 0.60 + hp_noise * 0.28) * (env_tc + bounce)
			"slab_seal":
				var env_ss: float = exp(-norm * 7.0)
				var click_hi: float = sin(TAU * 1480.0 * t) * exp(-norm * 18.0) * 0.55
				var body_lo: float = sin(TAU * freq_hz * t) * env_ss * 0.65
				sample = body_lo + click_hi + hp_noise * 0.22 * exp(-norm * 14.0)
			"gem_mint_chime":
				# Acorde ascendente C5-E5-G5-C6 brillante
				var acc: float = 0.0
				for n_idx: int in range(chime_freqs.size()):
					var start_t: float = float(n_idx) * 0.06
					if t >= start_t:
						var dt: float = t - start_t
						var env_n: float = exp(-dt * 5.2) * (1.0 - exp(-dt * 95.0))
						acc += sin(TAU * chime_freqs[n_idx] * dt) * env_n * 0.34
				sample = acc
			"shelf_place":
				var env_sp: float = exp(-norm * 9.0)
				var f_avg_sp: float = freq_hz + 0.5 * (freq_hz * 0.52 - freq_hz) * norm
				sample = (sin(TAU * f_avg_sp * t) * 0.72 + hp_noise * 0.18 * exp(-norm * 16.0)) * env_sp
			"footstep_wood":
				var env_fw: float = exp(-norm * 13.0) * (1.0 - exp(-norm * 80.0))
				var f_avg_fw: float = freq_hz + 0.5 * (freq_hz * 0.48 - freq_hz) * norm
				lp_state = lerpf(lp_state, white, 0.22)
				sample = (sin(TAU * f_avg_fw * t) * 0.55 + lp_state * 0.35) * env_fw
			"footstep_rug":
				var env_fr: float = sin(norm * PI) * exp(-norm * 5.0)
				lp_state = lerpf(lp_state, white, 0.14)
				sample = (sin(TAU * freq_hz * t) * 0.25 + lp_state * 0.50) * env_fr
			"crouch_cloth":
				var env_cc: float = sin(norm * PI) * exp(-norm * 3.8)
				lp_state = lerpf(lp_state, white, 0.10)
				sample = (lp_state * 0.42 + sin(TAU * freq_hz * t) * 0.08) * env_cc
			"binder_page":
				var env_bp: float = sin(norm * PI) * exp(-norm * 3.0)
				var f_avg_bp: float = freq_hz + 0.5 * (freq_hz * 1.35 - freq_hz) * norm
				lp_state = lerpf(lp_state, hp_noise, 0.24)
				sample = (lp_state * 0.48 + sin(TAU * f_avg_bp * t) * 0.12) * env_bp
			"cash_register":
				var env_cr1: float = exp(-norm * 10.0) * (1.0 - exp(-norm * 90.0))
				var cr2_d: float = maxf(0.0, norm - 0.28)
				var env_cr2: float = exp(-cr2_d * 8.0) * (1.0 - exp(-cr2_d * 90.0)) if norm >= 0.28 else 0.0
				var dt_cr2: float = maxf(0.0, t - 0.28 * duration_sec)
				sample = sin(TAU * freq_hz * t) * 0.42 * env_cr1 + sin(TAU * (freq_hz * 1.3348) * dt_cr2) * 0.46 * env_cr2
			"parcel_tape":
				var env_pt: float = sin(norm * PI) * exp(-norm * 2.2)
				var f_avg_pt: float = freq_hz * 0.85 + 0.5 * (freq_hz * 1.45 - freq_hz * 0.85) * norm
				sample = (hp_noise * 0.62 + sin(TAU * f_avg_pt * t) * 0.24) * env_pt
			"ui_tick":
				var env_ut: float = exp(-norm * 18.0)
				sample = (sin(TAU * freq_hz * t) * 0.55 + hp_noise * 0.18) * env_ut
			"day_chime":
				var env_dc1: float = exp(-norm * 6.5) * (1.0 - exp(-norm * 60.0))
				var env_dc2: float = exp(-maxf(0.0, norm - 0.24) * 5.2) * (1.0 - exp(-maxf(0.0, norm - 0.24) * 70.0)) if norm >= 0.24 else 0.0
				sample = sin(TAU * freq_hz * t) * 0.38 * env_dc1 + sin(TAU * (freq_hz * 1.498) * t) * 0.42 * env_dc2
			"error_buzz":
				var p1: float = exp(-absf(norm - 0.18) * 16.0)
				var p2: float = exp(-absf(norm - 0.66) * 16.0)
				sample = (sin(TAU * freq_hz * t) * 0.55 + sin(TAU * (freq_hz * 1.12) * t) * 0.25) * (p1 + p2) * 0.65
			"milestone_fanfare":
				var m_acc: float = 0.0
				for mi: int in range(milestone_freqs.size()):
					var ms_t: float = float(mi) * 0.055
					if t >= ms_t:
						var mdt: float = t - ms_t
						var menv: float = exp(-mdt * 4.5) * (1.0 - exp(-mdt * 90.0))
						m_acc += sin(TAU * milestone_freqs[mi] * mdt) * menv * 0.28
				sample = m_acc
			"uv_hum":
				var env_uv: float = sin(norm * PI) * (0.4 + 0.6 * exp(-norm * 4.0))
				var buzz: float = sin(TAU * freq_hz * t) * 0.45 + sin(TAU * freq_hz * 2.0 * t) * 0.25
				var click_uv: float = hp_noise * 0.45 * exp(-norm * 24.0)
				sample = buzz * env_uv + click_uv
			"slab_crack":
				var env_sc1: float = exp(-norm * 16.0)
				var env_sc2: float = exp(-absf(norm - 0.26) * 28.0) * 0.72
				var f_avg_sc: float = freq_hz + 0.5 * (freq_hz * 0.42 - freq_hz) * norm
				var snap_tone: float = sin(TAU * f_avg_sc * t)
				sample = (snap_tone * 0.52 + hp_noise * 0.68) * (env_sc1 + env_sc2) * 0.78
			"cloth_wipe":
				var env_cw: float = sin(norm * PI) * 0.85
				lp_state = lerpf(lp_state, hp_noise, 0.16)
				sample = (lp_state * 0.58 + sin(TAU * freq_hz * t) * 0.06) * env_cw
			"phone_scan":
				# Doble pitido de escáner de app: dos notas cortas, la segunda una quinta arriba
				var b1: float = exp(-absf(norm - 0.16) * 30.0) if norm < 0.42 else 0.0
				var b2: float = exp(-absf(norm - 0.62) * 30.0) if norm >= 0.42 else 0.0
				sample = sin(TAU * freq_hz * t) * 0.42 * b1 + sin(TAU * freq_hz * 1.335 * t) * 0.42 * b2
			"chase_reveal":
				# Arpegio ascendente de dos octavas con destellos: la carta estrella del sobre
				var c_acc: float = 0.0
				for ci: int in range(chase_freqs.size()):
					var cs_t: float = float(ci) * 0.075
					if t >= cs_t:
						var cdt: float = t - cs_t
						var cenv: float = exp(-cdt * 3.2) * (1.0 - exp(-cdt * 120.0))
						c_acc += sin(TAU * chase_freqs[ci] * cdt) * cenv * 0.2
				var sparkle: float = hp_noise * 0.08 * (0.5 + 0.5 * sin(TAU * 13.0 * t)) * exp(-norm * 2.5)
				sample = c_acc + sparkle
			_:
				sample = sin(TAU * freq_hz * t) * exp(-norm * 6.0) * 0.4

		var tail_fade: float = clampf(float(sample_count - 1 - i) / maxf(1.0, fade_samples), 0.0, 1.0)
		var s16: int = clampi(int(round(sample * tail_fade * 24000.0)), -32768, 32767)
		bytes.encode_s16(i * 2, s16)

	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = MIX_RATE
	wav.stereo = false
	wav.data = bytes
	return wav


func play_clip(kind: String, pitch: float = 1.0, volume_offset_db: float = 0.0) -> void:
	if DisplayServer.get_name() == "headless" or _players.is_empty():
		return
	if not _clips.has(kind):
		var spec_v: Variant = CLIP_SPECS.get(kind, null)
		if not (spec_v is Array) or (spec_v as Array).size() < 2:
			return
		var spec: Array = spec_v
		_clips[kind] = synthesize_clip(kind, float(spec[0]), float(spec[1]))

	var player: AudioStreamPlayer = null
	var count: int = _players.size()
	for offset: int in range(count):
		var idx: int = (_next_player_idx + offset) % count
		var cand: AudioStreamPlayer = _players[idx]
		if not cand.playing:
			player = cand
			_next_player_idx = (idx + 1) % count
			break
	if player == null:
		player = _players[_next_player_idx]
		_next_player_idx = (_next_player_idx + 1) % count

	var clip_var: Variant = _clips[kind]
	if clip_var is AudioStreamWAV:
		var clip: AudioStreamWAV = clip_var
		player.stream = clip
		player.pitch_scale = clampf(pitch, 0.5, 2.0)
		player.volume_db = -8.0 + volume_offset_db
		player.play()


func play_phone_scan() -> void:
	play_clip("phone_scan", 1.0, -4.0)


func play_chase_reveal() -> void:
	play_clip("chase_reveal", 1.0, 0.0)


func play_lamp_click() -> void:
	play_clip("lamp_click", randf_range(0.96, 1.05), -2.0)


func play_card_hover() -> void:
	var now: int = Time.get_ticks_msec()
	if now - _last_hover_ms < 85:
		return
	_last_hover_ms = now
	play_clip("card_hover", randf_range(0.92, 1.12), -9.0)


func play_card_flip() -> void:
	play_clip("card_flip", randf_range(0.94, 1.08), -2.0)


func play_foil_tear_step(mouse_speed_px: float) -> void:
	var now: int = Time.get_ticks_msec()
	if now - _last_tear_ms < TEAR_COOLDOWN_MS:
		return
	_last_tear_ms = now
	var speed_t: float = clampf(mouse_speed_px / 28.0, 0.0, 1.0)
	var pitch: float = lerpf(0.85, 1.55, speed_t)
	var vol: float = lerpf(-10.0, 1.5, speed_t)
	play_clip("foil_grain", pitch, vol)


func play_pack_pop() -> void:
	play_clip("pack_pop", 1.0, 1.5)


func play_card_slide(pitch: float = 1.0) -> void:
	play_clip("card_slide", pitch, -3.5)


func play_sleeve_slide(is_toploader: bool = false) -> void:
	if is_toploader:
		play_clip("toploader_click", randf_range(0.97, 1.04), -1.0)
	else:
		play_clip("sleeve_soft", randf_range(0.96, 1.06), -4.0)


func play_grade_fanfare(grade: int) -> void:
	play_clip("slab_seal", 1.0, 1.0)
	if grade >= 10:
		play_clip("gem_mint_chime", 1.0, 0.5)


func play_shelf_place() -> void:
	play_clip("shelf_place", randf_range(0.95, 1.05), -1.5)


func play_crouch_shift(crouching: bool) -> void:
	play_clip("crouch_cloth", 0.90 if crouching else 1.08, -12.5)


func play_binder_page() -> void:
	play_clip("binder_page", randf_range(0.94, 1.08), -5.0)


func play_cash_register() -> void:
	play_clip("cash_register", randf_range(0.97, 1.03), -2.5)


func play_parcel_tape() -> void:
	play_clip("parcel_tape", randf_range(0.95, 1.06), -4.0)


func play_ui_tick() -> void:
	play_clip("ui_tick", randf_range(0.95, 1.06), -11.0)


func play_day_chime() -> void:
	play_clip("day_chime", 1.0, -5.0)


func play_error_buzz() -> void:
	play_clip("error_buzz", 1.0, -5.5)


func play_milestone_fanfare() -> void:
	play_clip("milestone_fanfare", 1.0, -1.5)


func play_uv_toggle(is_on: bool) -> void:
	play_clip("uv_hum", 1.12 if is_on else 0.88, -4.0)


func play_slab_crack() -> void:
	play_clip("slab_crack", randf_range(0.95, 1.05), 0.5)


func play_cloth_wipe() -> void:
	play_clip("cloth_wipe", randf_range(0.94, 1.08), -3.5)


func play_footstep(on_rug: bool, intensity: float = 0.8, foot_side: int = 0) -> void:
	var now: int = Time.get_ticks_msec()
	var clamped_int: float = clampf(intensity, 0.0, 1.0)
	var cooldown_ms: int = int(roundf(lerpf(250.0, 165.0, clamped_int)))
	if now - _last_step_ms < cooldown_ms:
		return
	_last_step_ms = now

	var pitch: float = randf_range(0.93, 0.99) if foot_side == 0 else randf_range(1.01, 1.07)
	var wood_db: float = -4.8
	if clamped_int <= 0.80:
		var t_low: float = clampf((clamped_int - 0.45) / 0.35, 0.0, 1.0)
		wood_db = lerpf(-10.5, -4.8, t_low)
	else:
		var t_hi: float = clampf((clamped_int - 0.80) / 0.20, 0.0, 1.0)
		wood_db = lerpf(-4.8, -2.2, t_hi)

	if on_rug:
		play_clip("footstep_rug", pitch, wood_db - 2.0)
	else:
		play_clip("footstep_wood", pitch, wood_db)
