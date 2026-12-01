# FASE 3 — Estructura de Colecciones (Sets) y Productos Sellados

> Cómo se organiza el catálogo anual del TCG y qué productos se venden en tiendas/convenciones.
> Par de archivos: `03-colecciones-productos-sellados.json` (importable a SQLite/JSON).

## 1. Tipos de colecciones

| Categoría | Cadencia | Numeradas | Con secretas | Ejemplo |
| :--- | :--- | :---: | :---: | :--- |
| **Set Base de Generación** | 1 por era (1996/99, 2003, 2007, 2011, 2014, 2016, 2020, 2023, 2025) | 78–202 | 78–260 | Base Set (102), Scarlet & Violet (198) |
| **Expansión Principal** | 3–4 por año (feb–mar, may–jun, ago–sep, nov) | 130–215 | 160–280 | Twilight Masquerade, Surging Sparks |
| **Set Especial / Holiday** | 1–2 por año (ene y ago–sep) | 68–170 | 100–240 | Crown Zenith, 151, Prismatic Evolutions |
| **Mini Set** | Ocasional | 90–110 | 120–160 | Shrouded Fable (2024) |
| **Set de Aniversario** | Excepcional | 25–50 | 25–100 | Celebrations (2021, 25.º) |
| **Promos** | Continua | — (prefijos SVP/MEP) | — | Latas, blisters, torneos, eventos |

Las Secret Rares se numeran **por encima** del total base (ej. `215/198`) — regla derivada que el
simulador puede usar para detectarlas automáticamente. Los sets especiales EN usan sobres de **5 cartas**
con densidad de hits mayor por sobre (equivalentes a los *High-Class* japoneses).

## 2. Catálogo de eras y mecánica icónica de cada una

| Era | Años | Mecánicas icónicas de colección |
| :--- | :--- | :--- |
| **Clásica WotC** | 1996–2003 | 1st Edition / Shadowless, holo cosmos, nace el grading vintage |
| **e-Card** | 2002–03 | Cartas e-Reader escaneables, Crystal Type; Skyridge legendaria |
| **EX** | 2003–07 | Pokémon-ex clásicos (2 premios), Gold Star ★, doble tipo puntual |
| **Diamond & Pearl / Platinum** | 2007–09 | LV.X; energías básicas de Oscuridad/Metálico (2007) |
| **HeartGold SoulSilver** | 2010–11 | LEGEND de 2 piezas, Pokémon Prime |
| **Black & White** | 2011–13 | Pokémon-EX moderno, primeros Full Arts, debut ACE SPEC (2012), Plasma |
| **XY** | 2013–16 | Mega Evolution (2014), Primal, BREAK, Ancient Traits, debut Hada |
| **Sun & Moon** | 2016–19 | GX + Ataque GX, Prism Stars, TAG TEAM (2018), Rainbow Gold, Shiny Vault |
| **Sword & Shield** | 2020–23 | V/VMAX (2020), Celebrations 25.º y V-UNION (2021), VSTAR/Radiant (2022), regreso ACE SPEC + Galarian Gallery (2023), retiro Hada (2020), marcas D–F |
| **Scarlet & Violet** | 2023–25 | ex moderno + Tera (mar. 2023), rarezas IR/SAR/HR, borde plateado, código de set en caja, 151 (2023), Stellar Tera (2024), Master Ball (2025), marcas G–I |
| **Mega Evolution (actual)** | 2025– | MEGA ex de 3 premios y HP récord (~340–380), marcas I en adelante |

**Patrón de diseño clave:** cada era abre con un *set base* que redefine el sistema y cada 2–3 años
introduce una mecánica "coleccionable-first" (2 premios → Full Arts → Alt Art → Secret Gold). El churn
de mecánicas es deliberado: renueva la demanda de sellado cada temporada.

## 3. Productos sellados y MSRP (EN, dólares)

| Producto | Sobres | Extras | MSRP histórico | MSRP 2025–26 |
| :--- | :---: | :--- | :---: | :---: |
| Sobre individual (sleeved) | 1 | — | $3.99–4.49 | ~$4.99–5.99 |
| Blister de 2 | 2 | 1 promo foil | $9.99–12.99 | — |
| Blister de 3 | 3 | 1 promo | $14.99–16.99 | — |
| Booster Bundle | 6 | — | $23.94–26.99 | $26.94–29.99 |
| Tin (lata) | 4–6 | 1–2 promos | $24.99–29.99 | hasta $34.99 |
| Collection Box | 4–6 | 2–3 promos + pin/moneda | $26.99–34.99 | hasta $39.99 |
| **Elite Trainer Box** | **8 (SWSH) / 9 (SV) / 10 (especiales) / 11 (Pokémon Center)** | 65 sleeves, 45 energías, dados, moneda, guía, deck box, promo | $39.99–49.99 | **$49.99 std / $59.99 PC** |
| Premium Collection | 6–10 | figurita/accesorio + promos | $39.99–49.99 | hasta $59.99 |
| Booster Box (display 36) | 36 | — | ~$143 | ~$145–180 (poco publicado por TPCi) |
| **UPC (Ultra-Premium)** | 16–18 | promos exclusivas + accesorios premium | $99.99 | hasta $129.99 |
| Build & Battle (pre-release) | 4 | kit mazo 40 + promo | $29.99–34.99 | — |
| Trainer's Toolkit | 4–5 | cartas de soporte + guías | $24.99–29.99 | — |
| League Battle Deck | 0–4 | mazo competitivo 60 | $24.99–39.99 | — |
| Poster/Binder Collection | 4–6 | póster/carpeta + promos | $24.99–39.99 | — |

**JP (referencia rápida):** caja estándar = 30 sobres × 5 cartas (~¥5,400–6,600); High-Class Box =
10 sobres × 10–11 cartas con hit garantizado (~¥6,600–7,200); los sets EN combinan 2–3 sets JP.

**Notas de mercado:**
- Hubo **subida generalizada de precios en 2025** (sobres, bundles, ETBs); el ETB estándar pasó a 9 sobres.
- En picos de demanda el precio de calle supera el MSRP con creces (ETBs vendidos a $85–200 en 2025–26).
- Para el simulador: precio de calle ≈ MSRP × multiplicador de demanda (típicamente 1.5×–3.5× en picos).

## Fuentes

- [Pitt Poke Research — análisis de precios](https://pittpokeresearch.com)
- [PopStop — packs por ETB](https://popstop.co.nz/blogs/news/how-many-packs-come-in-a-pokemon-elite-trainer-box)
- [Samurai Sword Tokyo — ETB vs PC ETB](https://samuraiswordtokyo.com/blogs/news/how-many-packs-in-a-pokemon-elite-trainer-box-etb-vs-pc-etb)
- [Pokémon press — debut ex/Tera](https://press.pokemon.com/en/MEDIA-ALERT-New-Pokemon-Trading-Card-Game-Scarlet-Violet-Brings-Back-P)
- [Bulbapedia — Pokémon ex (TCG)](https://bulbapedia.bulbagarden.net/wiki/Pok%C3%A9mon_ex_(TCG))
