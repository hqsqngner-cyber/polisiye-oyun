## Bir eylemin sonucu: söylenen satırlar ve dosyaya eklenen kartlar.
extends RefCounted

## Her satır: {"speaker": String, "text": String}
var lines: Array[Dictionary] = []
## Dosyaya yeni eklenen kart tanımları (vaka verisindeki sözlükler).
var new_cards: Array[Dictionary] = []
var success := false


func add(speaker: String, text: String) -> void:
	lines.append({"speaker": speaker, "text": text})


func has_speaker(speaker: String) -> bool:
	for l in lines:
		if l.speaker == speaker:
			return true
	return false
