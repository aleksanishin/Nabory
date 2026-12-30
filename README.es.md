# Nabory

<p align="center">
  <img src="docs/nabory-layers.png" width="128" alt="Icono de Nabory">
</p>

[English](README.md)

**Corrige el texto que escribes con la distribución de teclado equivocada en el Mac.** Si querías escribir `hola` y salió `рщдф`, Nabory puede corregir la palabra y cambiar la fuente de entrada para que sigas escribiendo.

| Escribiste | Querías escribir |
| --- | --- |
| `рщдф` | `hola` |
| `руддщ` | `hello` |
| `ghbdtn` | `привет` |

Para quienes alternan entre **ABC, ruso y español**. La interfaz está disponible en español, inglés y ruso. Las correcciones se procesan en el Mac, sin guardar un historial de escritura ni usar el portapapeles.

[Compilar desde el código fuente](#compilar-desde-el-código-fuente) · [Atajos](#atajos) · [Privacidad](#privacidad) · [Informar de un problema](https://github.com/aleksanishin/Nabory/issues)

## Qué hace

- Corrige una palabra y cambia de distribución cuando identifica que se usó la equivocada.
- Puedes deshacer una corrección automática con la tecla de cambio de distribución. Si la pulsas otra vez inmediatamente, Nabory recuerda la palabra como excepción. Retroceso solo borra.
- Puedes gestionar, importar y exportar tus propias excepciones.
- Pulsa dos veces Mayús para convertir la última palabra o el texto seleccionado, incluso si no está en el diccionario.
- Nabory está activo por defecto en las aplicaciones con campos compatibles, incluidos los servicios de mensajería, los terminales y los editores de código. Los gestores de contraseñas siguen excluidos.
- Omite los campos de texto seguros y aplica filtros para detectar posibles contraseñas, direcciones web, correos, rutas de archivos y palabras con formato de código.
- También puede corregir una mayúscula accidental al principio de una palabra. La corrección de erratas comunes y la restauración de la letra rusa ё son opcionales y vienen desactivadas.

## Compilar desde el código fuente

Necesitas **macOS 13 o posterior** y las herramientas de línea de comandos de Apple:

```bash
xcode-select --install
```

Cuando termine la instalación:

```bash
git clone https://github.com/aleksanishin/Nabory.git
cd Nabory
./build.sh
open dist/Nabory.app
```

En el primer inicio, permite el acceso en **Ajustes del Sistema → Privacidad y seguridad → Accesibilidad**. Nabory lo necesita para leer y sustituir texto en campos de edición compatibles. No pide acceso total al disco. Si ya tiene permiso pero ves `!` junto al icono de Nabory en la barra de menús, cierra Nabory desde su menú y vuelve a abrirlo.

## Atajos

| Acción | Atajo predeterminado |
| --- | --- |
| Cambiar de distribución | Pulsar Control una vez |
| Deshacer una corrección automática | Pulsar Control justo después de la corrección |
| Recordar la palabra como excepción | Pulsar Control otra vez inmediatamente |
| Convertir la última palabra o el texto seleccionado | Pulsar Mayús dos veces |
| Pausar o reanudar la corrección automática | Mayús izquierda + Mayús derecha |

En **Solo manual en aplicaciones** puedes mantener los atajos y desactivar la corrección automática en una app. Cada app admite una sola regla. Desmárcala para volver al modo general.

En **Desactivar en aplicaciones** marca una app para excluirla o desmárcala para volver a usar Nabory. Usa **Elegir aplicaciones…** para añadir apps que no están abiertas.

**Solo cambio de distribución** indica que el editor no permite comprobar el campo, el cursor o el texto, o que la primera comprobación tardó demasiado. Pulsa Control para cambiar la distribución al seguir escribiendo. La corrección automática y la conversión con doble Mayús quedan desactivadas en ese campo. Al hacer clic en otro campo, pulsar Tab o cambiar de aplicación, Nabory vuelve a comprobar la compatibilidad.

En el menú, elige **Desactivar sonido** para silenciar el doble clic al cambiar de distribución. Para recuperarlo, elige **Activar sonido**.

En **Ajustes → General** puedes cambiar el idioma de la interfaz y probar la escritura. En **Correcciones** puedes activar la letra rusa ё. Tras una breve pausa, Nabory cambia `все в порядке` por `всё в порядке` y conserva `все люди`. Esta regla comprueba hasta 32 caracteres al final de un campo compatible y reconoce un conjunto limitado de frases.

Puedes gestionar las palabras excluidas en **Excepciones** y cambiar la tecla de distribución en **Ajustes → Teclas**. Si Nabory no reconoce una palabra, prueba la conversión manual en un campo compatible.

## Privacidad

Nabory no guarda un historial de escritura ni envía el texto que tecleas. En el Mac se guardan hasta 500 pares de palabras aprendidos, las excepciones, los ajustes y las reglas por aplicación. El menú indica si la entrada segura está activa o si no se pudo acceder al campo de texto. El registro local de decisiones está desactivado por defecto. Cuando lo activas, registra el tipo de decisión y la longitud de la palabra, no el texto escrito.

## Pruebas y comentarios

```bash
./test.sh
./test.sh --mac
```

La primera orden comprueba las reglas de corrección. La segunda comprueba también el diccionario del sistema y la sustitución en un campo de texto normal. Para informar de un problema, indica tu versión de macOS, las distribuciones activadas y la aplicación en la que ocurrió. Incluye un **ejemplo inventado** que permita reproducirlo, no contraseñas ni texto privado.
