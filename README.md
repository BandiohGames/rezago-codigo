# REZAGO · código

*Spanish first; English below.*

El código de **REZAGO**, un juego de deducción sobre cartas perdidas que hice en solitario en Godot 4
y publiqué gratis en itch.io en octubre de 2026, en 8 idiomas, para Windows y Mac.

- **Jugar:** https://bandioh-games.itch.io/rezago
- **Cómo lo hice:** https://bandiohgames.github.io/rezago

Está todo el código del juego (GDScript), sus pruebas y varias herramientas en Python. **No están las imágenes, los sonidos
ni las cartas**, porque las cartas traen las soluciones: solo va una, como ejemplo del formato. Por eso el proyecto se puede leer, pero no ejecutar.

## Por dónde empezar

| Archivo | Qué resuelve |
|---|---|
| `autoload/juego/fundamento.gd` | **El hilo rojo**: decide si dos pistas unidas prueban de verdad a dónde va una carta (`cruce_valido`). |
| `autoload/juego/` | **Las reglas del juego**, en capas: `base` → `pistas` → `fundamento` → `barrio` → `noche`. No conocen pantallas, así que se prueban solas. |
| `scenes/componentes/lente.gd` | **La lupa**: vuelve a dibujar la mesa a mayor resolución dentro del cristal, para que la letra chica se lea nítida. |
| `autoload/datos_parser.gd` y `datos/cartas/n1_comico1.txt` | **Las cartas como datos**: cada carta es un archivo de texto con su sobre, sus pistas y su solución. |
| `herramientas/validar_datos.gd` | Avisa antes de publicar si una carta quedó mal escrita o una pista no se puede conseguir. |
| `tests/smoke.gd` | Juega una noche completa sin abrir ninguna pantalla y comprueba el resultado. |
| `herramientas/publicar.py` | Prueba, empaqueta y sube las versiones de Windows y Mac con un solo comando. |

## Cómo lo trabajé

Diseñé el juego e hice la dirección de arte. Gran parte de las cartas partió de borradores de Claude, que leí, corregí y reescribí. Lo programé con **Claude Code** como asistente: yo decidía
qué se hacía, revisaba cada cambio y lo probaba jugando. Muchos comentarios guardan esas decisiones; donde dicen «Esteban: …», es una
corrección mía después de jugar.

## Uso

El código se publica para leerlo. Si quieres reutilizar algo, escríbeme: bandioh.games@gmail.com

---

## English

The code of **REZAGO**, a deduction game about lost letters that I made on my own in Godot 4 and released for free on itch.io in
October 2026, in 8 languages, for Windows and Mac.

- **Play it:** https://bandioh-games.itch.io/rezago
- **How I made it:** https://bandiohgames.github.io/rezago

All of the game's code (GDScript) is here, with its tests and several Python tools. **The images, sounds and letters are not included**,
because the letters contain the solutions: there is only one, as a sample of the format. So the project can be read, but not run.

**Where to start:** `autoload/juego/fundamento.gd` decides whether two linked clues really prove where a letter goes (the red thread).
`autoload/juego/` holds the game rules in layers that know nothing about screens, so they can be tested on their own.
`scenes/componentes/lente.gd` is the magnifier, which redraws the desk at a higher resolution inside the glass.
`tests/smoke.gd` plays a whole night without opening a single screen, and `herramientas/publicar.py` tests, packages and uploads both builds.

**How I worked:** I designed the game and directed its art. Many of the letters started as drafts by Claude, which I read, corrected and rewrote. I programmed it with **Claude Code** as an assistant: I decided
what to build, reviewed every change and tested it by playing. Many comments record those decisions (in Spanish); where they say “Esteban: …”, it is a
correction I made after playing.

The code is published to be read. If you want to reuse any of it, write to me: bandioh.games@gmail.com
