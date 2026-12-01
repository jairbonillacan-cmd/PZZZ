class_name DeskAudioManager
extends Node
## Sintetizador procedural de audio foley en memoria (PCM 16-bit WAV) sin archivos externos.

const MIX_RATE: int = 44100
const POOL_SIZE: int = 8
const TEAR_COOLDOWN_MS: int = 45
const FOOTSTEP_COOLDOWN_MS: int = 210

var _clips: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _next_player_idx: int = 0
var _last_tear_ms: int = 0
var _last_hover_ms: int = 0
var _last_step_ms: int = 0


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		return

	_clips["lamp_click"] = synthesize_clip("lamp_click", 0.045, 1650.0)
	_clips["card_hover"] = synthesize_clip("card_hover", 0.040, 1200.0)
	_clips["card_flip"] = synthesize_clip("card_flip", 0.095, 320.0)
	_clips["foil_grain"] = synthesize_clip("foil_grain", 0.055, 2400.0)
	_clips["pack_pop"] = synthesize_clip("pack_pop", 0.130, 520.0)
	_clips["card_slide"] = synthesize_clip("card_slide", 0.090, 340.0)
	_clips["sleeve_soft"] = synthesize_clip("sleeve_soft", 0.120, 950.0)
	_clips["toploader_click"] = synthesize_clip("toploader_click", 0.080, 1080.0)
	_clips["slab_seal"] = synthesize_clip("slab_seal", 0.145, 210.0)
	_clips["gem_mint_chime"] = synthesize_clip("gem_mint_chime", 0.460, 523.25)
	_clips["shelf_place"] = synthesize_clip("shelf_place", 0.105, 145.0)
	_clips["footstep_wood"] = synthesize_clip("footstep_wood", 0.075, 135.0)
	_clips["footstep_rug"] = synthesize_clip("footstep_rug", 0.080, 95.0)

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

	for i: int in range(sample_count):
		var t: float = float(i) / float(MIX_RATE)
		var norm: float = float(i) / float(sample_count)
		var white: float = rng.randf_range(-1.0, 1.0)
		var hp_noise: float = white - prev_noise * 0.85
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
				var f_sweep: float = lerpf(freq_hz, freq_hz * 1.65, norm)
				sample = (sin(TAU * f_sweep * t) * 0.30 + hp_noise * 0.45) * env_f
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
				var freqs: Array[float] = [freq_hz, freq_hz * 1.25, freq_hz * 1.5, freq_hz * 2.0]
				var acc: float = 0.0
				for n_idx: int in range(freqs.size()):
					var start_t: float = float(n_idx) * 0.06
					if t >= start_t:
						var dt: float = t - start_t
						var env_n: float = exp(-dt * 5.2) * (1.0 - exp(-dt * 95.0))
						acc += sin(TAU * freqs[n_idx] * dt) * env_n * 0.34
				sample = acc
			"shelf_place":
				var env_sp: float = exp(-norm * 9.0)
				var thud_f: float = lerpf(freq_hz, freq_hz * 0.52, norm)
				sample = (sin(TAU * thud_f * t) * 0.72 + hp_noise * 0.18 * exp(-norm * 16.0)) * env_sp
			"footstep_wood":
				var env_fw: float = exp(-norm * 13.0) * (1.0 - exp(-norm * 80.0))
				var step_f: float = lerpf(freq_hz, freq_hz * 0.48, norm)
				lp_state = lerpf(lp_state, white, 0.22)
				sample = (sin(TAU * step_f * t) * 0.55 + lp_state * 0.35) * env_fw
			"footstep_rug":
				var env_fr: float = sin(norm * PI) * exp(-norm * 5.0)
				lp_state = lerpf(lp_state, white, 0.14)
				sample = (sin(TAU * freq_hz * t) * 0.25 + lp_state * 0.50) * env_fr
			_:
				sample = sin(TAU * freq_hz * t) * exp(-norm * 6.0) * 0.4

		var s16: int = clampi(int(round(sample * 24000.0)), -32768, 32767)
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
		return

	var player: AudioStreamPlayer = _players[_next_player_idx]
	_next_player_idx = (_next_player_idx + 1) % _players.size()
	var clip_var: Variant = _clips[kind]
	if clip_var is AudioStreamWAV:
		var clip: AudioStreamWAV = clip_var
		player.stream = clip
		player.pitch_scale = clampf(pitch, 0.5, 2.0)
		player.volume_db = -8.0 + volume_offset_db
		player.play()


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


func play_sleeve_slide(is_toploader: bool) -> void:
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


func play_footstep(on_rug: bool) -> void:
	var now: int = Time.get_ticks_msec()
	if now - _last_step_ms < FOOTSTEP_COOLDOWN_MS:
		return
	_last_step_ms = now
	if on_rug:
		play_clip("footstep_rug", randf_range(0.93, 1.07), -6.5)
	else:
		play_clip("footstep_wood", randf_range(0.93, 1.07), -4.5)
