extends SceneTree
## Misst die Stimme mit erzeugten Tönen: Bytes je Sprecher, Rechenzeit, Verzögerung und Überbrücktes bei Verlust und Schwankung.
##   godot --headless --path . -s res://tools/voice_measure.gd

const VoiceTest := preload("res://tests/voice_test.gd")
## ENet, UDP, IPv4 und Ethernet je Paket.
const WRAP := 8 + 8 + 20 + 18


func _init() -> void:
	var tone := ToneSource.new(VoiceCodec.RATE)
	var blocks: Array[PackedFloat32Array] = []
	for i in 3000:
		var block := PackedFloat32Array()
		for k in VoiceCodec.BLOCK:
			block.append(tone.sample(float(i * VoiceCodec.BLOCK + k) / VoiceCodec.RATE))
		blocks.append(block)
	var codec := VoiceCodec.new()
	var began := Time.get_ticks_usec()
	var data: Array[PackedByteArray] = []
	for block in blocks:
		data.append(codec.pack(block))
	print("packen %.3f ms je 20 ms Sprache" % ((Time.get_ticks_usec() - began) / 1000.0 / blocks.size()))
	var stream := VoiceStream.new()
	began = Time.get_ticks_usec()
	for i in data.size():
		stream.take(i, false, data[i])
		if i >= NetRules.VOICE_WAIT:
			stream.pull()
	print("auspacken und dämpfen %.3f ms" % ((Time.get_ticks_usec() - began) / 1000.0 / blocks.size()))
	var packet := NetPack.pack([NetSession.VOICE, 100000, false, data[0]]).size()
	print("Paket %d Bytes, beim Reden %.1f kB/s, mit allen Köpfen %.1f kB/s" % [packet, packet * 0.05, (packet + WRAP) * 0.05])
	for setup: Array in [[0.0, 0.0], [0.0, 0.03], [0.05, 0.03], [0.1, 0.05]]:
		var got: Dictionary = VoiceTest.listen(blocks, setup[0], setup[1])
		print("Verlust %d %%, Schwankung %d ms: überbrückt %.1f %%, Verzögerung %d ms ohne Laufzeit, dazu %d ms am Lautsprecher" % [
				setup[0] * 100, setup[1] * 1000, 100.0 * got.bridged / got.played, got.delay * 1000, (NetRules.VOICE_RESERVE + 0.01) * 1000])
	quit()
