# PZZZ — Mesa de Tasación

Simulador 3D en primera persona de coleccionismo de cartas, hecho en **Godot 4.7**. Abres sobres en tu escritorio,
examinas cada carta con lupa, luz UV y guía de centrado, la mandas a gradear con una de cuatro certificadoras y la
vendes en línea o en convenciones. Los precios no se ven "por arte de magia": los consultas en **Coleqtr**, la app de
precios de tu cel, como hace un dealer en una mesa de evento.

## Cómo jugar

| Dónde | Tecla | Acción |
|---|---|---|
| Cuarto | `W A S D` · `Shift` · `Ctrl` | Moverse · correr · agacharse |
| Cuarto | `E` / clic | Interactuar (sentarse en el escritorio, portátil, mostrador, repisa) |
| Siempre | `Tab` | Sacar / guardar el cel (Coleqtr) |
| Siempre | `B` · `M` · `N` · `O` | Álbum · Mercado · Envíos a gradeo · Ajustes |
| Escritorio | `P` / `Espacio` · `Q` | Abrir sobre · revelar todo |
| Escritorio | `1` `2` `3` · `L` · `R` · `Esc` | Vistas · lámpara · repartir muestra · levantarse |
| Inspección | `V` `Z` `C` `G` · `U` · `X` `T` · `H` | Voltear, zoom, esquinas, guía · luz UV · funda, toploader · repisa |
| Inspección | `J` · `K` · `I` · `Y` | Elegir certificadora · gradear · publicar · abrir slab |

El primer día te guía con metas en el panel superior izquierdo (abrir un sobre, consultar un precio, publicar, vender).

### Cómo se gana dinero

- **Abrir sobres pierde un poco en promedio** (un sobre vale ~80% de su precio; 1 de cada 4 sale ganador y la carta
  estrella sale ~1 de cada 100). Es un juego de habilidad, no de suerte:
- **Gradear gemas**: una carta bien centrada y sin desgaste puede valer ×5 como PCA 10.
- **Comprar con información**: escanea con el cel y revisa la condición con la lupa antes de pagar. Los vendedores
  de convención piden cerca del precio de la app; ofrécele 60–80% y negocia.
- **Vender bien**: el marketplace en línea cobra 11% + $0.30; en convención los compradores abren bajo y regatear paga.

## Ejecutar

- `Abrir_Juego.bat` — lanza el juego.
- `Abrir_Editor.bat` — abre el proyecto en el editor de Godot.

Ambos buscan Godot 4.7 instalado con `winget install GodotEngine.GodotEngine` o en `%LOCALAPPDATA%\Programs\Godot`.

## Herramientas de desarrollo

Todas corren con el binario de consola de Godot (`tools/find_godot.ps1` lo localiza). Ninguna escribe en tus partidas.

| Herramienta | Qué hace | Uso |
|---|---|---|
| `tools/verify.ps1` | Importa recursos y corre la suite headless (`tests/run_tests.gd`). Debe terminar con 0 FAIL. | `powershell -ExecutionPolicy Bypass -File tools/verify.ps1` |
| `tools/balance_sim.gd` | Juega N días con 4 estrategias (sin hacer nada, solo abrir sobres, jugar a ciegas, dealer) y reporta efectivo, patrimonio y valor esperado de cada sobre. Correrla tras tocar precios o economía. | `Godot_console --headless --path . -s res://tools/balance_sim.gd -- 45 6 salida.csv` |
| `tools/capture_ui.gd` | Recorre las pantallas principales (menú, estación, apertura, inspección, cel, álbum, mercado…) y guarda capturas. Necesita ventana. | `Godot_console --path . -s res://tools/capture_ui.gd -- carpeta_salida` |
| `tools/card_gallery.gd` | Renderiza el frente de todas las cartas de un set en una cuadrícula PNG. | `Godot_console --path . -s res://tools/card_gallery.gd -- set_01_origins galeria.png` |

## Estructura

```text
data/
  config/   Economía, certificadoras, mercado, convenciones, metas, mejoras y guía de precios (Coleqtr)
  sets/     Génesis Prismática (20 cartas), Eclipse Abisal (14) y Orígenes 1999 (6, vintage)
scripts/
  autoload/ Bus de eventos, base de datos de cartas, carrera (perfil, inventario, mercado), ajustes, audio
  domain/   Modelos puros (carta, condición, perfil, inventario)
  services/ Lógica pura: gradeo, sobres, mercado, convenciones, precios, guardado, metas
  cards/ packs/ station/ player/ room/ interactables/   Presentación 3D
  ui/       HUD (scripts/ui/hud), cel y app Coleqtr (scripts/ui/phone), modales, tema "Mesa de Tasación"
tests/      Suite headless
tools/      Verificación, simulación de balance, capturas y galería
docs/       Capturas de la interfaz (ignoradas por el importador de Godot)
```

Las reglas técnicas (capas, tipado estático, datos en JSON, higiene headless) están en [RULES.md](RULES.md).
