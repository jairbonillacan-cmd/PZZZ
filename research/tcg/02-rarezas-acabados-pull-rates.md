# FASE 2 — Rarezas, Acabados Visuales, Errores de Imprenta y Pull Rates

> Sistema de escasez y economía del sobreno del Pokémon TCG como molde para la IP original.
> Par de archivos: `02-rarezas-acabados-pull-rates.json` (importable a SQLite/JSON).

## 1. Sistema de rarezas — era Scarlet & Violet (2023–2026)

| Código | Símbolo impreso | Nombre | Qué suele ser | Cartas por set | Tier colecc. |
| :---: | :--- | :--- | :--- | :---: | :---: |
| C | ● círculo negro | Común | Relleno del set, elegible reverse holo | 45–60 | 1 |
| U | ◆ diamante negro | Poco común | Elegible reverse holo | 30–55 | 1 |
| R | ★ estrella negra | Rara | El slot "rare" garantizado del sobre (holo) | 15–25 | 2 |
| RR | ★★ dos estrellas negras | Doble Rara | Pokémon ex de marco estándar | 20–35 | 2 |
| UR | 1 estrella plateada | Ultra Rara | Full Art texturizada de ex/Entrenador | 15–25 | 3 |
| ACE | tratamiento magenta hiper-colorido | ACE SPEC | Item/Tool/Stadium/Energía única (1 por mazo) | 0–7 | 3 |
| IR | 1 estrella dorada | Rara Ilustrada | Arte narrativo full-bleed, foil texturizado | 6–12 | 4 |
| HR | símbolo hiper dorado | Hiper Rara | Foil dorado grabado completo, numeración secreta | 3–8 | 4 |
| SAR | 2 estrellas doradas | Rara Ilustrada Especial | Chase principal del set moderno | 4–10 | 5 |
| SH | varía por set | Variocolor (Shiny) | Solo sets especiales (ej. Paldean Fates) | 0–40 | 4 |
| PROMO | texto "PROMO" | Promocional | Fuera de numeración (SVP/MEP) | — | 2 |

**Sistemas históricos:** WotC (1999–2003) usaba ●/◆/★ con variantes *1st Edition*/*shadowless*; las eras
EX–SWSH mantuvieron ●/◆/★ con estrellas múltiples para Ultra/Secret y códigos de catálogo
(Rare Holo, Rare Ultra, Rare Secret). En SV **se eliminó el símbolo gráfico de set** (sustituido por la
caja de código de 3 letras) y se adoptó el sistema de estrellas descrito arriba.

## 2. Acabados físicos y holográficos

| Acabado | Descripción | Tier |
| :--- | :--- | :---: |
| Normal | Cartulina mate sin foil | 1 |
| Holo normal | Foil solo en la ventana de arte (cosmos clásico en WotC; oleaje/ondas en eras EX–DP) | 2 |
| Reverse Holo | Todo foil excepto el arte. Patrones modernos: estándar, **Poké Ball** y **Master Ball** (Prismatic Evolutions 2025 trajo los tres a la vez) | 2 |
| Patrón Master Ball | Siluetas de Master Ball en el foil. Debut: Pokémon 151 japonés (2023); llegada masiva en inglés: Prismatic Evolutions (2025). ~5% de las criaturas no-Entrenador | 5 |
| Foil grabado/texturizado | Textura táctil sobre full arts (UR, IR, SAR) | 4 |
| Foil dorado grabado | Hiper Raras doradas completas | 4 |

## 3. Errores de imprenta conocidos

| Error | Descripción | Impacto en valor |
| :--- | :--- | :--- |
| Off-center / Miscut | Corte desplazado; leve (<2 mm) casi no afecta; severo (borde perdido o carta vecina visible) premium alto si es graduable | Alto si severo |
| Crimped | Borde aplastado por la selladora del sobre | Medio |
| Holo Bleed | Tinta holográfica fuera de la ventana de arte; defecto de fábrica documentado en tiradas de la era SV | Suele bajar valor; extremos pagan premium |
| Líneas de imprenta | Línea/hilo de holo cruzando el arte | Medio |
| Tinta faltante/desvanecida | Capa de tinta ausente o desvanecida | Medio |
| Sin símbolo de rareza | Error clásico de la era Base Set | Alto si auténtico |

## 4. Anatomía del sobre y pull rates reales

### Formatos de sobre
| Formato | Cartas/sobre | Sobres/caja | Garantía |
| :--- | :---: | :---: | :--- |
| EN estándar (sets principales) | 10 + 1 energía básica + código digital | 36 | 1 reverse holo + 1 slot rare |
| EN set especial (ej. Crown Zenith) | 5 | 36 | Hit garantizado por sobre |
| JP estándar | 5 | 30 | — |
| JP High-Class | 10–11 | 10 | Hit garantizado por sobre |

### Probabilidades comunitarias (era SV) — **no hay cifras oficiales físicas** (solo TCG Live)

| Métrica | Por sobre | Por caja (36) | Fuente (muestra) |
| :--- | :--- | :---: | :--- |
| SIR (cualquiera del set) | 2–4% (~1/33) | 0.7–1.5 | CardShopLive (1.728 sobres: 3.01%) |
| Hiper Rara dorada | 1.5–2.5% (~1/54) | 0.5–0.9 | CardShopLive (1.85%) |
| SIR chase concreta | 0.3–1% (1/100–250) | ~0.1–0.3 | TCGplayer 151 (Charizard ex 0.44%) |
| Una alt-art concreta | ~1/300 | ~0.12 | Estudio Reddit de 5.184 sobres (1/303) |
| Master Ball (cualquier carta) | ~4.9% (1/20) | ~1.8 | DripShop, Prismatic Evolutions |
| "Full hits" totales (UR+IR+SAR+HR) | — | **4–6** | CardTracker (Surging Sparks); cajas SV ≈ 2× hits vs cajas SWSH |

> Regla de oro de diseño: la economía emocional del sobre se construye con un **piso garantizado** (reverse holo + rare)
> y una **cola larga** (IR→SAR→HR→Master Ball) cuya suma da ~4–6 "hits" por caja. Nuestro simulador debe reproducir
> esa curva, no los valores absolutos.

## Fuentes

- [TCGplayer — Cómo cambian las rarezas en SV](https://www.tcgplayer.com/content/article/How-Pok%C3%A9mon-Card-Rarities-Are-Changing-in-Scarlet-Violet/d3d9fbf9-5501-4c34-bdfd-4e47c9900312/)
- [CGC — Rarity Symbols Guide](https://www.cgcgrading.com/news/articles/pokemon-rarity-symbols-5eVJ014Vl6Zs4GDNfoG3YB)
- [CardShopLive — SV hit rates (1.728 sobres)](https://cardshoplive.com/pages/hit-rates-for-pokemon-tcg-scarlet-and-violet)
- [TCGplayer — 151 Pull Rates](https://www.tcgplayer.com/content/article/Pok%C3%A9mon-TCG-Scarlet-Violet%E2%80%94151-Pull-Rates/)
- [Reddit — estudio 5.184 sobres](https://www.reddit.com/r/PokemonTCG/comments/1270h5a/)
- [CardTracker — Pull rates por caja](https://cardtracker.au/insights/guides/pokemon-card-pull-rates)
- [PokéBeach — Prismatic: tres patrones reverse holo](https://www.pokebeach.com/forums/threads/%E2%80%9Cprismatic-evolutions%E2%80%9D-to-feature-three-sets-of-reverse-holos.155548)
- [PokéFolio — guía de patrones holo](https://www.pokefolio.eu/en/blog/pokemon-holo-patterns-guide-masterball-cosmos)
- [PreGradeCards — Master Ball holo](https://pregradecards.com/wiki/master-ball-holo)
