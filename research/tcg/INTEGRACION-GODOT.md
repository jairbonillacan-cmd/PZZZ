# Guía de Integración — Investigación TCG → Simulador Godot (PZZZ/Dekimon)

> Cómo conectar los 10 fases de investigación (`research/tcg/`) con el pipeline de datos que el juego
> **ya tiene** (`card_database.gd` → `data/sets/*.json` → `CardDefinition.from_dict`).

## 1. Qué ya existe en el juego (inventario real)

| Sistema | Archivo | Estado |
| :--- | :--- | :--- |
| Loader de sets | `scripts/autoload/card_database.gd` | carga `data/sets/set_01_origins.json`, `set_02_abyss.json`, `set_vintage_1999.json` |
| Modelo de carta | `scripts/domain/card_definition.gd` | solo-criatura; `from_dict` ignora claves desconocidas (extensible sin riesgo) |
| Condiciones | `scripts/domain/card_condition.gd` | listo para las 5 condiciones de la Fase 7 |
| Tienda | `data/config/economy_config.json` | sobres 5 cartas, bundle ×6, caja ×20, precios USD |
| Grading | `data/config/grading_config.json` | PCA/VGS/CGA/LGA (análogos PSA/BGS/CGC) |
| Renders | `scripts/cards/*`, `shaders/card_*.gdshader` | render 3D por `art_layout` + paletas |

## 2. Mapeos clave (investigación → juego)

| Investigación | Clave del juego | Acción |
| :--- | :--- | :--- |
| Rarezas C/U/R/RR/UR/IR/SAR/HR/RELIC | `common`…`hyper_rare_gold` | añadir `special_illustration_rare` y `relic_spec` a `hit_slot_weights` |
| Sobres de 10 cartas (era moderna) | `cards_per_pack: 5` | mantener 5 (pacing digital) o añadir variante de 10 para sets futuros |
| Curva de hits verificada (Fase 2) | `hit_slot_weights` actual (holo 52 / ex 26 / IR 15 / HR 7) | añadir pesos: SAR ~2.5, RELIC ~1, renormalizar |
| Fórmula de precio (Fase 8) | `market_prices_usd` por acabado | usar como guía de tuning: base_rarity × condición × demanda × grado |
| Multiplicadores de condición (Fase 8) | `grading_config.json` | validar que los tiers del juego reflejen NM 100% → Damaged 10–20% |
| 5 condiciones (Fase 7) | `card_condition.gd` | nombres ES: Dormido/Paralizado/Confuso/Quemado/Envenenado |
| Entrenadores/energías (Fase 10) | `CardDefinition` | añadir campos opcionales `supertype`, `trainer_subtype`, `effect_text`, `provides_energy` |
| Roadmap/nombres (Fase 9) | `economy_config.json` shop_items | añadir Lata / Caja de Élite / UPC / Kit de Escaramuza como nuevos `shop_items` |

## 3. Pasos concretos recomendados (orden de implementación)

1. **Extender `CardDefinition`** con los 4 campos opcionales de la Fase 10 (~15 líneas; el loader ya tolera claves nuevas).
2. **Actualizar `hit_slot_weights`** de GPR/EAB con la curva completa (SAR/RELIC) — calibra el "feeling" de apertura con datos reales.
3. **Autoría del Set 01 completo (150 cartas):** generar criaturas con el prompt de Gemini (corpus Fase 5) pidiendo salida en el **formato JSON del juego** (id `gpr_XXX`, `palette_primary/secondary`, `effect_tag`, `market_prices_usd`), y volcar los 37 entrenadores + 3 energías ya diseñados (Fase 10, ejemplos incluidos).
4. **Nuevo `shop_items`:** Lata, Caja de Élite (9 sobres), UPC (16–18), Kit de Escaramuza — con los precios análogos de la Fase 3.
5. **Minijuegos de economía (Fase 8):** grading ya existe → añadir multiplicador 9→10 (×3–10) y detección de falsas (5 tests) como mecánica de compra/venta.
6. **Calendario (Fase 6):** roadmap Año 1 = `release_order` propuesto (DLM 0 · GPR 1 · DRO 2 · EAB 3 · Coronas 4) + rotación anual por marcas A–D.

## 4. Notas técnicas

- `research/tcg/` es **documentación de referencia** (no se carga en runtime); los datos jugables viven en `data/sets/` y `data/config/`.
- Los JSON de investigación usan claves distintas a las del juego — usa las tablas de mapeo de arriba; no renombrar claves del juego (ya hay UI y guardados apoyados en ellas).
- La numeración de secretas (`136–150`) y la regla `is_secret = número > total_base` (Fase 1) aplican tal cual al ampliar GPR a 150.
