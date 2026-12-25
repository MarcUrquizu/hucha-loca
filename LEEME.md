# Hucha Loca
- `juego/`: el juego (HTML) y `version.json`.
- `android/`: la app de Android. `HuchaLoca.apk` es la app ya compilada.
- `ios/`: la app de iPhone. GitHub la compila sola y la deja en Releases.

## Sacar una versión nueva
1. Cambia `juego/index.html`.
2. `python publicar.py "Qué hay de nuevo"`
3. Commit y push a `main`. Las apps preguntan al abrirse: Actualizar o No actualizar.

`hucha.keystore` es la firma del APK. Guárdala y no la subas nunca.
