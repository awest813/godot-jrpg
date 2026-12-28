## A tune, or the sound of a place, with how it is played.
class_name Music extends Resource

@export var stream: AudioStream
@export_range(-80.0, 6.0) var volume_db: float = 0.0
@export_range(0.01, 4.0) var pitch_scale: float = 1.0
@export var loop: bool = true
## Where it goes on after the end, in seconds. What is before is only heard once.
@export var loop_start: float = 0.0

var bus: StringName = &"Music"

## The stream, set to repeat like this says instead of how the file was imported.
func get_stream() -> AudioStream:
	if stream is AudioStreamWAV:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD if loop else AudioStreamWAV.LOOP_DISABLED
		stream.loop_begin = int(loop_start * stream.mix_rate)
		stream.loop_end = int(stream.get_length() * stream.mix_rate)
	elif stream is AudioStreamOggVorbis or stream is AudioStreamMP3:
		stream.loop = loop
		stream.loop_offset = loop_start
	return stream
