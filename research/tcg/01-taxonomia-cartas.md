# FASE 1 — Taxonomía de Cartas, Tipos Elementales y Anatomía de Carta

> Investigación de referencia del ecosistema Pokémon TCG (1996 → Mega Evolution 2025–2026) como molde
> estructural para la IP original del simulador. Datos volátiles verificados en línea (diciembre 2026).
> Par de archivos: `01-taxonomia-cartas.json` (importable a SQLite/JSON).

## 1. Supertipos

| Supertipo | Referencia TCG | % típico del set base |
| :--- | :--- | :---: |
| Criatura | `Pokemon` | 76% – 83% |
| Entrenador | `Trainer` | 15% – 22% |
| Energía | `Energy` | 1% – 3% (excluye energías básicas sin numerar del sobre) |

## 2. Criaturas — etapas y mecánicas especiales (Rule Box)

### Etapas estándar
| Etapa | Premios al caer | % del pool de criaturas | Nota |
| :--- | :---: | :---: | :--- |
| Básica | 1 | 48% – 55% | Entra directo desde la mano |
| Fase 1 | 1 | 32% – 38% | Evoluciona sobre Básica |
| Fase 2 | 1 | 10% – 16% | Evoluciona sobre Fase 1 (o Rare Candy) |
| Bebé *(histórico Neo–DP)* | 1 | — | Hoy impresas como Básicas normales |
| Restaurada *(histórico BW)* | 1 | — | Hoy los fósiles son Fase 1 sobre un Objeto |

### Mecánicas especiales por era (criatura con Rule Box)
| Mecánica | Era | Etapas permitidas | Premios | Restricción de mazo |
| :--- | :--- | :--- | :---: | :--- |
| Gold Star ★ | EX | Básica | 1 | 1 en todo el mazo |
| ex clásica | EX | Básica/1/2 | 2 | 4 |
| LV.X | DP/Platinum | Level-Up | 1 | 4 |
| LEGEND | HGSS | Par de 2 cartas | 2 | 4 |
| EX | BW/XY | Básica | 2 | 4 |
| Mega-EX | XY | Mega | 2 | 4 (termina el turno) |
| BREAK | XY | Break | 1 | 4 |
| GX | SM | Básica/1/2 | 2 | 4 |
| TAG TEAM GX | SM | Básica (dúo/trío) | 3 | 4 |
| Prism Star ◇ | SM | Básica | 1 | 1 por nombre |
| V | SWSH | Básica | 2 | 4 |
| VMAX | SWSH | Sobre V | 3 | 4 |
| VSTAR | SWSH | Sobre VMAX | 2 | 4 |
| V-UNION | SWSH | 4 piezas | 3 | 1 set de piezas |
| Radiant | SWSH | Básica (variocolor) | 1 | 1 en todo el mazo |
| ex moderno | SV–ME | Básica/1/2 | 2 | 4 |
| Tera ex | SV | Básica/1/2 | 2 | 4 (no recibe daño en banca) |
| Mega Evolution ex | ME (sep 2025) | Básica/1/2 | **3** | 4 (PS muy altos, ataque potenciado) |

**Etiquetas transversales de mazo:** ACE SPEC (1 por mazo; Item/Tool/Stadium/Energía especial; BW y SV 2024+),
Ancient / Future (SV), Pokémon de Entrenador (Gym, DP, retorno 2025).

## 3. Entrenadores

| Subtipo | Límite por turno | Persiste en mesa | % de los Trainers del set |
| :--- | :--- | :--- | :---: |
| Objeto (Item) | Ilimitado | No (descarte) | 40% – 50% |
| Partidario (Supporter) | 1 | No (descarte) | 30% – 40% |
| Herramienta (Tool) | Ilimitado (1 por criatura) | Sí (equipada) | 10% – 18% *(subtipo independiente desde SV 2023)* |
| Estadio (Stadium) | 1 | Sí (afecta a ambos; reemplaza al anterior) | 8% – 15% |

## 4. Energías

| Subtipo | Límite en mazo | Notas |
| :--- | :--- | :--- |
| Básica | Sin límite | 1 garantizada por sobre moderno; 8 tipos con energía básica (Dragón e Incoloro no) |
| Especial | 4 por nombre (1 si es ACE SPEC/Prism) | 1–4 cartas numeradas por expansión |

## 5. Tipos elementales (rangos en expansión principal, sin secretas)

| Tipo | Código | Energía básica | % del set base | % del pool criaturas | Debilidad típica |
| :--- | :---: | :---: | :---: | :---: | :--- |
| Agua | W | Sí | 11–15 | 14–19 | Rayo/Metálico |
| Planta | G | Sí | 10–14 | 12–16 | Fuego |
| Psíquico | P | Sí | 10–14 | 13–18 | Oscuridad/Metálico |
| Lucha | F | Sí | 9–13 | 11–16 | Psíquico/Planta |
| Incoloro | C | No | 7–11 | 9–14 | Lucha/Rayo |
| Oscuridad | D | Sí (desde 2007) | 7–11 | 9–13 | Planta/Lucha |
| Fuego | R | Sí | 7–11 | 9–13 | Agua |
| Rayo | L | Sí | 6–9 | 8–11 | Lucha |
| Metálico | M | Sí (desde 2007) | 4–7 | 5–9 | Fuego |
| Dragón | N | **No** (costes mixtos) | 0–4 | 0–5 | Ninguna (moderno) |
| Hada | Y | Sí | **Retirado** (2014–2020, absorbido en Psíquico) | — | Metálico |

Notas: Oscuridad/Metálico nacieron como energías especiales en Neo (2000); básicas desde DP (2007).
Dragón debutó en 2012, pausa 2020–2021, regresó en Evolving Skies (2021). Cartas de doble tipo existieron
en 2004, 2006 y 2016 (mecánica puntual de sets especiales).

## 6. Anatomía de la carta (zonas y campos)

| Zona | Campos |
| :--- | :--- |
| **A. Header** | `subtypes` (etiqueta de etapa/subtipo), `evolves_from` (con miniatura de pre-evolución en SV), `name`, `hp` (múltiplos de 10; básicas comunes 40–130, Fase 2 ex 300–340, Mega ex 340–380), `element_types`, `faction_tags` |
| **B. Art Frame** | `art_layout_mode` (standard_box / full_art / illustration_full_bleed), `species_strip` (NO./categoría/altura/peso — solo cartas estándar), banner especial (ej. regla Tera) |
| **C. Body** | `abilities` (0–1; históricamente Pokémon Power/Poké-Power/Poké-Body), `attacks[]` (1–2: coste[], nombre, daño + modificador +/×/-, texto), `rules_text` (Trainer/Energía), `rule_box` (ej. "2 Prize cards") |
| **D. Combat Bar** | `weakness` (×2 moderno; antes +10/+20/+30), `resistance` (-30 moderno; ~65–75% de cartas no tienen), `retreat_cost` (0–4, rara vez 5) |
| **E. Footer** | `illustrator` (Illus. …, inferior izquierda), `set_code` (caja de 3 letras desde SV: SVI/PAL/TEF…; antes símbolo gráfico), `regulation_mark` (letra D–I, inferior izquierda; 2026–27 legales H/I/J), `collector_number` (`001/198`; secretas > total: `215/198`; promos con prefijo SVP/MEP), `rarity_symbol`, `flavor_text` (solo estándar), `copyright_line`, `border_style` (plateado desde SV; amarillo 1999–2022; dorado en HR) |
| **F. Física** | 63 × 88 mm (~0.716), grosor 0.30–0.34 mm, esquina ~3 mm, ~1.7–2.0 g, cartón tricapa con núcleo opaco (negro occidental / azul japonés) |

## Fuentes

- [Bulbapedia — Standard format (TCG)](https://bulbapedia.bulbagarden.net/wiki/Standard_format_(TCG))
- [Bulbapedia — 2026-27 Standard format](https://bulbapedia.bulbagarden.net/wiki/2026-27_Standard_format_(TCG))
- [Play! Pokémon Rules](https://play.pokemon.com/en-us/resources/rules)
- [PokéBeach — Mega Evolution announcement](https://www.pokebeach.com/forums/threads/%E2%80%9Cmega-evolution%E2%80%9D-pokemon-tcg-set-announced-for-september.156129)
- [Tistaminis — Mega Evolution mechanics](https://tistaminis.com/blogs/blog/pokemon-mega-evolutions-base-set-release-chase-cards-how-it-compares-to-scarlet-violet)
