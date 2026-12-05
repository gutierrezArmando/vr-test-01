extends AudioStreamPlayer
## Nodo "Musica" (en main.tscn).
## Arrastra tu cancion (.ogg / .mp3 / .wav) a la propiedad "Stream" en el Inspector.
## Suena desde la pantalla START y se repite sola (aunque el archivo no tenga loop activado).

func _ready() -> void:
	finished.connect(_al_terminar)
	if stream != null and not playing:
		play()


func _al_terminar() -> void:
	if stream != null:
		play()
