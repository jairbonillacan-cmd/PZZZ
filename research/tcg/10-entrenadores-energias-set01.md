# FASE 10 — Los 37 Entrenadores + 3 Energías Especiales de Génesis Prismática (Set 01)

> Diseño completo y original de la parte no-criatura del Set 01, derivado de la taxonomía funcional
> de la Fase 7. Nombres y efectos 100% Dekimon. Par: `10-entrenadores-energias-set01.json`
> (incluye 2 cartas de ejemplo en el **formato JSON exacto del juego**).

## 0. Extensión de esquema necesaria (retro-compatible)

`CardDefinition` actual es solo-criatura. Los entrenadores/energías requieren campos **opcionales**
nuevos (el loader actual ignora claves desconocidas, así que nada se rompe):

| Campo nuevo | Valores | Nota |
| :--- | :--- | :--- |
| `supertype` | `creature` (default) / `trainer` / `energy` | filtro para render y reglas |
| `trainer_subtype` | `item` / `supporter` / `tool` / `stadium` | solo entrenadores |
| `effect_text` | string | texto de regla completo |
| `provides_energy` | `["any"]`, `["metal","metal"]`… | solo energías |

## 1. Objetos (16, incluye la RELIC SPEC)

| # | Carta | Rol | Rareza | Efecto (resumen) |
| :---: | :--- | :--- | :---: | :--- |
| 011 | Lupa del Cartógrafo | búsqueda | U | mira 5 superiores, toma 1 básica |
| 012 | Red de Investigación | búsqueda | R | busca cualquier criatura |
| 013 | Brújula de Piedra | aceleración | U | busca energía y únela |
| 014 | Cuaderno de Campo | robo | U | roba 2, descarta 1 |
| 015 | Termo de Yerbas | robo | C | moneda: roba 3 / 1 |
| 016 | Tizana del Mercado | curación | U | cura 30 + quita 1 condición |
| 017 | Ungüento de Musgo | curación | U | cura 50 en banca |
| 018 | Trenza Veloz | movilidad | C | cambio gratis |
| 019 | Cuerda de Escalada | movilidad | R | retirada sin coste |
| 020 | Campana de Regreso | recuperación | U | revive básica del descarte |
| 021 | Carbón de Ceniza | aceleración | R | energía de mano a banca |
| 022 | Espejo Pulido | protección | U | bloquea efectos 1 turno |
| 023 | Campanilla Tramposa | disrupción | U | descarte aleatorio rival 1 |
| 024 | Carpetas del Coleccionista | tecnología | U | arregla el top-deck |
| 025 | Selladora de Sobre | robo | C | baraja 2, roba 1 |
| 026 | **Orbe del Primer Alba** | **RELIC SPEC** | RS | roba hasta 3, 1 vez por turno |

## 2. Partidarios (11)

| # | Carta | Rol | R | Efecto |
| :---: | :--- | :--- | :---: | :--- |
| 027 | Investigadora Naela | robo | R | roba 3 |
| 028 | Cartógrafo Bex | robo | R | descarta mano, roba 5 |
| 029 | Guardabosques Irune | búsqueda | R | 2 criaturas a mano |
| 030 | Criadora Sol | búsq.+acel. | U | básica a banca + energía |
| 031 | Armera Tov | aceleración | R | 2 energías del descarte a banca |
| 032 | Docente Marlo | curación | U | cura 60 + limpia condiciones |
| 033 | Contrabandista Yugo | disrupción | R | baraja 1 carta de su mano |
| 034 | Adivina Vess | disrupción | R | rival roba 2; recorta su mano a 6 |
| 035 | Cocinera Brama | robo+curación | U | cura 30, roba 2 |
| 036 | Reclutador Kipp | recuperación | U | 2 del descarte al mazo, roba 1 |
| 037 | Campeón Dex | finisher | R | ≤2 premios: roba 3, +30 daño este turno |

## 3. Herramientas (6)

| # | Carta | Rol | R | Efecto |
| :---: | :--- | :--- | :---: | :--- |
| 038 | Peto de Corteza | protección | U | -20 daño de cada ataque |
| 039 | Foco de Brío | movilidad | U | retirada -1 |
| 040 | Amuleto Salina | protección | R | bloquea habilidades rivales |
| 041 | Cascabel de Trineo | movilidad | C | retirada -2 si tiene energía |
| 042 | Dado del Viajero | protección | U | blindaje en banca |
| 043 | Gafas del Comisario | ofensiva | U | ignora Resistencia |

## 4. Estadios (4)

| # | Carta | Rol | R | Efecto |
| :---: | :--- | :--- | :---: | :--- |
| 044 | Plaza del Alba | robo | R | +1 robo al inicio de turno (regla estándar: 1 estadio en juego) |
| 045 | Feria Nocturna | disrupción | U | básicas hacen -10 |
| 046 | Arrecife de Salyx | disrupción | R | retirada ≥3 bloqueada |
| 047 | Mercado Flotante | tecnología | U | roba 1 al perder tu activa |

## 5. Energías Especiales (3)

| # | Carta | R | Provee | Efecto |
| :---: | :--- | :---: | :--- | :--- |
| 148 | Energía Prisma | R | cualquier tipo ×1 | máx. 1 Prisma por criatura |
| 149 | Energía Doble Férrea | R | Metálico ×2 | — |
| 150 | Energía Refugio | U | Incoloro ×1 | -20 daño a la criatura unida |

## 6. Validación

**37 entrenadores exactos** (16 + 11 + 6 + 4) + 3 energías — cumple la distribución de la Fase 4.
Reparto interno: C4 · U17 · R16 · RS1 (los entrenadores consumen parte del presupuesto C32/U32/R20;
ajustar junto a las 95 criaturas al montar el set completo de 150). IDs: `gpr_011…047` +
`gpr_148/149/150` (136–150 reservado a secretas). Cada carta lleva `effect_tag` listo para el
sistema de implementación por tags que ya usa el juego.
