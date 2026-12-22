class_name TowerTrack extends Resource

@export var tacts: Array[int]
@export var sounds: Array[AudioStream]


func sound_at(beat: int) -> AudioStream:
	if tacts.is_empty():
		return null
	var index := tacts[beat % tacts.size()]
	return sounds[index - 1] if index > 0 and index <= sounds.size() else null
