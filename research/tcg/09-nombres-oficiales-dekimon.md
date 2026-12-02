# FASE 9 — Nombres Oficiales Dekimon (canon ratificado + roadmap nombrado)

> Este documento **ratifica** el canon ya vivo en el juego (`data/sets/*.json`) y nombra los huecos
> del roadmap Año 1. Todo lo "propuesto" queda sujeto a tu veto. Par: `09-nombres-oficiales-dekimon.json`.

## 1. Canon ya en producción (ratificado, no tocar)

| Pieza | Nombre | Código | Estado |
| :--- | :--- | :---: | :--- |
| Set 01 (mes 3) | **Génesis Prismática** | `GPR` | ratificado · ampliar de 10 → 150 cartas |
| Set 02 (mes 9) | **Eclipse Abisal** | `EAB` | ratificado · firma: acabado Cosmos Holo |
| Set vintage | `set_vintage_1999` | — | ratificado (retro de tienda) |
| Grading | PCA / VGS / CGA / LGA | — | ratificado (análogos de PSA/BGS/CGC/modernas) |
| Criaturas iniciales | Pyrokit, Aquafin, Sylvaling, Voltrix | — | ratificado |

## 2. Era y roadmap Año 1 nombrado

**Era 1 = "Serie Génesis"** (marcas de regulación `A`→`D`, 36 meses, rotación anual).

| Mes | Lanzamiento | Código | Tipo | Cartas | Estado |
| :---: | :--- | :---: | :--- | :---: | :--- |
| 0 | **Starter Lab** *(prop.)* | `DLM` | demo | 45 | nuevo (alt.: Cuna Salvaje, Semillero) |
| 3 | **Génesis Prismática** | `GPR` | principal base | 150 | ratificado |
| 6 | **Reliquias del Orbe** *(prop.)* | `DRO` | especial | 80 | nuevo (alt.: Fragmentos del Alba, Vaultos Antiguos) |
| 9 | **Eclipse Abisal** | `EAB` | principal | 150 | ratificado |
| 12 | **Coronas Solar y Lunar** *(prop.)* | `DCS`/`DCL` | dual especial | 80 | nuevo (alt.: Sol de Bravo / Ola de Sal) |

`release_order` propuesto al integrar: DLM 0 · GPR 1 · DRO 2 · EAB 3 · Coronas 4 (EAB pasa de 2 a 3).
La **Era 2** se nombra al cerrar la Era 1 (patrón del sector: cada ~3 años).

## 3. Productos (alineados con `economy_config.json`)

| Producto | Nombre en tienda | Sobres | Estado |
| :--- | :--- | :---: | :--- |
| Sobre | `Sobre <SET> (COD)` | 5 cartas (1 Reverse + 1 Hit garantizado) | ratificado |
| Bundle | `Bundle 6 Sobres <SET> (-10%)` | 6 | ratificado |
| Booster Box | `Booster Box 20 Sobres <SET> (-18%)` | 20 | ratificado *(opcional: añadir "Display 36" premium)* |
| Lata *(prop.)* | `Lata <Tema> (<SET>)` | 4–6 + promo DKP | nuevo |
| Caja de Élite *(prop.)* | ETB de `<SET>` | 9 + accesorios | nuevo |
| Caja Ultra-Premium *(prop.)* | UPC de la Era | 16–18 | nuevo |
| Kit de Escaramuza *(prop.)* | prerelease | 4 + mazo 40 | nuevo |

## 4. Mapeo de rarezas y acabados (investigación ↔ juego)

| Investigación (Fase 2) | Clave del juego |
| :--- | :--- |
| C / U / R | `common` / `uncommon` / `rare` |
| Rare holo | `holo_rare` |
| RR (ex) | `double_rare_ex` |
| UR | `ultra_rare` |
| IR | `illustration_rare` |
| SAR | `special_illustration_rare` *(a añadir a `hit_slot_weights`)* |
| HR dorada | `hyper_rare_gold` |
| RELIC SPEC | `relic_spec` *(nuevo)* |

Acabados existentes: `standard`, `reverse_holo`, `cosmos_holo` → **añadir**: `textured_etched`,
`gold_etched`, `capture_pattern_supreme` (~5%, análogo Master Ball) y `first_edition_stamp` (solo vintage).

## 5. Mecánicas, promos y mundo

- **Mecánicas:** 2 premios = `Dekimon X` · 3 premios = `X ULTRA / Deka-Omega` · item único = `RELIC SPEC` · foil máximo = `Patrón Captura Suprema`.
- **Promos:** serie continua `DKP-001…` (latas, eventos, logros, convenciones).
- **Condiciones (ES):** Dormido · Paralizado · Confuso · Quemado · Envenenado.
- **Mundo (prop.):** Región **Arvella** · **Profesora Ravel** · rival **Kiro** · mercader **Doña Tiple**.
- **Moneda:** el juego ya usa USD en `economy_config.json` — opcional añadir nombre de fantasía para UI ("Sello", ₴) sin tocar la economía.

## 6. Reglas de naming (recordatorio)

Criaturas: 2–4 sílabas + sufijo (`-eko, -aru, -za, -ling, -or, -ux, -ade`), prohibido `-mon` por
criatura. Sets: nombre evocador + código de 3 letras único. Todo "propuesto" espera tu veto.
