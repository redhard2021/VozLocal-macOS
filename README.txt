VozLocal 8.3 · Beta para macOS 15 o posterior
Creado por Nicolas Stella

Esta edición está en pruebas. Antes de usarla en reuniones de trabajo, probala con otra persona que haya dado su consentimiento.

1. Abrí el DMG y arrastrá VozLocal a Aplicaciones. Abrí la app desde ahí. Es una compilación de prueba con firma local, sin Developer ID ni notarización. Si tu empresa bloquea la apertura, consultá con TI.
2. En Opciones > Audio elegí el micrófono. La salida puede quedar en la actual. Si elegís otra, se cambia la salida predeterminada de macOS. La captura de audio del sistema incluye sonidos de otras apps.
3. En Transcripción elegí el idioma, modelo y vocabulario. Base usa CPU. Turbo utiliza Metal cuando está disponible. Si querés volver a transcribir, activá Conservar audio.
4. Iniciá con el círculo verde. Autorizá Micrófono y Grabación de pantalla y audio del sistema en Ajustes del Sistema > Privacidad y seguridad. Si macOS lo solicita, salí y abrí la app de nuevo. VozLocal solo guarda audio, incluso si estás silenciado en la llamada.
5. Comprobá ambas barras de nivel y detené con el cuadrado rojo. El resultado se guarda en Documentos/VozLocal. Los archivos pueden sincronizarse con iCloud. Si se genera texto de ambas voces y no elegiste conservar los audios, se eliminan las pistas.
6. El ícono de onda de la barra de menús permite mostrar la barra, grabar, abrir archivos y salir. La X oculta la app. En Ventana podés cambiar la opacidad, fijar la barra e iniciar al entrar en macOS.

Chrome opcional
En la barra de menús elegí Vincular con Chrome. Abrí chrome://extensions en Google Chrome y activá Modo de desarrollador si tu organización lo permite. Elegí Cargar extensión sin empaquetar y seleccioná la carpeta que se abrió. Podés pegar la ruta con Cmd+Shift+G:
~/Library/Application Support/VozLocal/Chrome

Fijá VozLocal y activá la transcripción automática solo con consentimiento. Recargá las pestañas existentes. Probá Google Meet, Teams web o Zoom web y verificá el indicador REC. El reconocimiento depende de la interfaz del sitio, no avisa a los demás participantes y puede fallar. Solo se procesa una llamada a la vez. El interruptor del complemento permite desactivar el inicio automático. Para desinstalar, desvinculá Chrome, eliminá la extensión y desactivá Iniciar con macOS antes de eliminar la aplicación.

