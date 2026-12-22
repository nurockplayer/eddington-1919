extends "res://scripts/v2/audio_director.gd"
## Local cues use the same SFX bus, gain controls and voice pool as the expedition.
func _build_foley_bank() -> void:
	super._build_foley_bank()
	_foley_bank["pawl"] = _catch()
	_foley_bank["split"] = _split()

func _catch() -> AudioStreamWAV:
	var s := _lowpass_noise(int(0.26*SAMPLE_RATE),4300.0)
	for i in s.size():
		var t := float(i)/SAMPLE_RATE
		var latch := maxf(0,t-0.043)
		var ring := sin(TAU*842*t)+0.42*sin(TAU*1968*t)
		var hit := 0.58*s[i]*exp(-138*t)+0.24*ring*exp(-27*t)
		s[i] = _attack(t,0.001)*hit+0.32*_attack(latch,0.002)*sin(TAU*173*latch)*exp(-32*latch)
	return _pack_wav(s)

func _split() -> AudioStreamWAV:
	var s := _lowpass_noise(int(0.48*SAMPLE_RATE),5300.0)
	var body := _lowpass_noise(s.size(),510.0)
	for i in s.size():
		var t := float(i)/SAMPLE_RATE
		var snap := _attack(t,0.001)*exp(-46*t)
		for offset: float in [0.025,0.066,0.076,0.12,0.185]:
			var u := maxf(0,t-offset)
			snap += 0.74*_attack(u,0.001)*exp(-111*u-5*offset)
		var fall := maxf(0,t-0.039)
		var thud := sin(TAU*(124-67*fall)*fall)+0.52*sin(TAU*247*fall)
		s[i] = 0.72*s[i]*snap+_attack(fall,0.003)*exp(-12*fall)*(1.24*body[i]+0.23*thud)
	return _pack_wav(s)
