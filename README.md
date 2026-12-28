# VozLocal para macOS

Beta de la aplicación de escritorio para macOS 15 y versiones posteriores. [Guía de prueba](README.txt). El paquete se compila para Intel y Apple Silicon. No requiere enviar audio a servidores.

## Compilación

En GitHub Actions, elegí **VozLocal → Run workflow**. El flujo Swift comprueba los cambios en cada push. El flujo de empaquetado descarga los tres modelos, comprueba sus hashes, compila whisper.cpp, genera dos binarios Swift universales y verifica la firma local de la aplicación. Antes de generar la imagen de disco ejecuta el motor con dos pistas de prueba y verifica que haya texto atribuido a ambas.

En una Mac con Xcode 16 o posterior y CMake, ejecutá desde un checkout limpio:

```sh
bash deps.sh
bash build.sh
```

El DMG usa firma ad hoc. No está notarizado ni pensado para distribución pública.

## Validación en hardware

- Al iniciar por primera vez, verificar los permisos de micrófono y captura de audio del sistema. Cerrar y abrir la aplicación si macOS lo pide.
- En una llamada de prueba, alternar voces y silencio. Comparar niveles y tiempos en el TXT. Probar auriculares Bluetooth y micrófono integrado.
- Confirmar que el selector de salida cambia la salida predeterminada del sistema. ScreenCaptureKit capta audio del sistema y no aísla una única salida física.
- Probar inicio y fin automáticos en Meet, Teams y Zoom web. Confirmar que no se grabe en la sala de espera, al salir o después de detener manualmente.
- Verificar cierre con X, recuperación desde el menú, inicio de sesión, posición y opacidad.
- Probar Base y Turbo y reprocesar una reunión de más de diez minutos con vocabulario personalizado.

No subir grabaciones, preferencias ni transcripciones reales a GitHub. El ejemplo de prueba se descarga del proyecto whisper.cpp durante la compilación.

