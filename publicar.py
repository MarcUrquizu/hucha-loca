#!/usr/bin/env python3
"""Prepara una version nueva del juego.
Uso:  python publicar.py "Que hay de nuevo"
Sube el numero en juego/version.json. Despues haz commit y push: las apps avisaran solas."""
import hashlib, json, pathlib, sys
d = pathlib.Path(__file__).parent / 'juego'
f = d / 'version.json'
# siempre con saltos de linea LF, para que la huella coincida con lo que sirve GitHub
html = (d / 'index.html').read_bytes().replace(b'\r\n', b'\n')
(d / 'index.html').write_bytes(html)
v = json.loads(f.read_text('utf-8'))['version'] + 1 if f.exists() else 1
notas = sys.argv[1] if len(sys.argv) > 1 else 'Mejoras en el juego'
datos = {'version': v, 'notas': notas, 'sha256': hashlib.sha256(html).hexdigest()}
f.write_bytes((json.dumps(datos, ensure_ascii=False, indent=2) + '\n').encode('utf-8'))
print('Version', v, 'lista. Ahora haz commit y push.')
