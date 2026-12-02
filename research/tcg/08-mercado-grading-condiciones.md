# FASE 8 — Mercado Real: Singles, Condiciones, Grading y Falsificaciones

> Cómo funciona de verdad el mercado secundario — el corazón de tu simulador de **vendedor**.
> Par de archivos: `08-mercado-grading-condiciones.json`.

## 1. Condiciones físicas (cartas "raw") y multiplicadores de valor

| Condición | Multiplicador vs NM | Criterio |
| :--- | :---: | :--- |
| Mint / Near Mint | 95–100% | sin marcas, bordes nítidos |
| Lightly Played | 60–75% | roce leve |
| Moderately Played | 40–55% | marcas visibles |
| Heavily Played | 25–35% | desgaste fuerte |
| Damaged | 10–20% | pliegues/manchas serias |

## 2. Grading profesional (verificado)

| Casa | Escala | Nota |
| :--- | :--- | :--- |
| PSA | 1–10 enteros | criterios: centrado, esquinas, bordes, superficie; **Gem Mint 10 = máximo premium** |
| BGS | 1–10 con medios puntos + 4 subgrados | Black Label Pristine = cima |
| CGC | 1–10 con subescala | coste medio |

- Equivalencia raw→grado: NM ≈ PSA 7–9 · LP ≈ PSA 5–7 · MP ≈ PSA 3–5.
- Coste: **$15–100+** por carta (tier premium para cartas >$1,000).
- El paso **9→10 multiplica el valor muchas veces**; un 10 de chase vale 3–10× su precio raw.
- Las **population reports** (copias por grado) son driver público de precio.

## 3. Récords de subasta reales (verificados)

| Pieza | Precio |
| :--- | ---: |
| Promo de ilustración de 1998 (récord absoluto; misma carta comprada en $5.275M en 2022) | **$16.5M** |
| Clásica Fase 2 fuego holo 1st Edition (venta privada) | $1.385M |
| Shadowless 1st Edition PSA 10 (Heritage) | $550k |
| Misma carta PSA 10 (venta 2022) | $420k |
| Holo 1st Edition PSA 10 | $213.5k |
| Promo de ilustración en grado medio (PSA 5) | $344k |

**Lección Dekimon:** el top del mercado = escasez extrema (promos de evento) + grado 10 verificado.
Tu sim necesita promos de evento únicas y un **minijuego de grading**.

## 4. Precios de singles por rareza (rangos reales de mercado)

| Rareza | USD |
| :--- | :---: |
| Común | 0.05–0.38 |
| Poco común | 0.10–0.50 |
| Rara holo | 0.50–5 |
| Doble rara (ex) | 1–12 |
| Ultra rara | 3–25 |
| IR / HR dorada | 8–60 |
| SAR chase | 25–300 |
| Holo vintage / stamped | 20–1,000 |
| Chase en Gem Mint 10 | 500–5,000 |

## 5. La verdad matemática de los sobres (verificada)

**Abrir sobres recientes devuelve en promedio 30–54% de lo gastado.** Comunes y uncommons aportan
centavos; las IR/SAR/HR concentran casi todo el valor esperado. La gente abre sobres por
*entretenimiento*, no por retorno — y esa es exactamente la dinámica que tu juego debe reproducir:
sobres divertidos (curva de hits), singles eficientes (mercado real).

## 6. Drivers de precio (para el motor de mercado del juego)

| Driver | Efecto |
| :--- | :--- |
| Meta competitivo | carta dominante sube 5–20× en semanas; cae tras ban/rotación |
| Estado y grado | NM→PSA10 = 2–10× |
| Escasez/población | promos de evento y 1st Edition mandan |
| Edad del set | rotación hunde competitivos; sube nostálgicos con los años |
| Hype cultural | películas/streamers/anuncios: picos 2–5× |

## 7. Detección de falsificaciones (listo como mecánica de juego)

1. **Test de luz:** la carta real tiene núcleo opaco — la luz no la atraviesa.
2. **Peso/grosor:** real ~1.7–2.0 g y 0.30–0.34 mm.
3. **Textura/impresión:** foil texturizado y microimpresión ausentes en falsas.
4. **Color/centrado:** colores apagados y descentrado delatan reimpresiones.
5. **Tipografía de símbolos:** fuentes ligeramente distintas.

## 8. Especificación económica Dekimon

```
precio = base_por_rareza × multiplicador_condición × multiplicador_demanda(metá/rotación/hype) × bonus_grado
```

- **Base sugerida (moneda):** común 0.1 · uncommon 0.25 · rara 1 · doble rara 4 · ultra 10 · IR 25 · SAR 80 · HR 15 · RELIC 40 · promo evento 150.
- **Tienda NPC:** compra al 40–70% del mercado → el jugador gana por arbitraje, grading exitoso y detección de falsas.
- **Grading como minijuego:** enviar carta con coste de moneda → grado = tirada ponderada por condición real → grado 10 multiplica ×3–10.
- 6 condiciones: mint · near_mint · lightly_played · moderately_played · heavily_played · damaged.

## Fuentes

- [PSA Grading Standards](https://www.psacard.com/gradingstandards) · [Heritage — TCG Card Grading](https://comics.ha.com/tutorial/tcg-card-grading.s)
- [BGS Complete Guide](https://pregradecards.com/blog/bgs-grading-complete-guide) · [PSA vs BGS vs CGC](https://majorsportscards.com/blogs/news/understanding-card-grading-psa-vs-bgs-vs-cgc-explained)
- [TCGplayer — Rarity guide](https://www.tcgplayer.com/content/article/How-to-Tell-the-Rarity-of-a-Pok%C3%A9mon-Card/3bc6c211-f4ce-4c4d-b823-74f3790ebaeb/)
- [r/PokeInvesting — EV de cada set reciente](https://www.reddit.com/r/PokeInvesting/comments/1usnz6u/) · [TheExpectedValue.com](https://theexpectedvalue.com/pokemon) · [PokemonPriceTracker](https://www.pokemonpricetracker.com/sets) · [Evolvault pull-rate calculator](https://evolvault.com/pages/pokemon-pull-rate-calculator) · [pkmn.gg precios por rareza](https://www.pkmn.gg/most-expensive-rarities/common)
