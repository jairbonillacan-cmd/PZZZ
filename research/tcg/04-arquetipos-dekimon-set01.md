# FASE 4 — Mapa de Arquetipos de Criaturas y Diseño del Set 01 de **Dekimon**

> Molde estructural para generar criaturas 100% originales. Los datos describen *roles de diseño*,
> nunca nombres ni lore de la franquicia de referencia. Par de archivos: `04-arquetipos-dekimon-set01.json`.

## 0. Reglas de naming para Dekimon (para el pipeline con Gemini)

| Regla | Detalle |
| :--- | :--- |
| **Generar desde el arquetipo** | Entrada = `arquetipo + tipo elemental + tema natural + estructura evolutiva`. Salida = criatura original. Nunca partir del nombre de una especie existente. |
| **Evitar puns de nombres** | Un "calco fonético" de una especie concreta sí puede colisionar con marca registrada. Los patrones estructurales no. |
| **Sufijo por criatura** | Evitar el sufijo `-mon` por criatura (patrón de la competencia y de otras franquicias). Reservarlo solo para el nombre de marca si se acepta posicionamiento parodia. Opciones propias: `-eko`, `-aru`, `-za`, `-ling`, `-or`, `-ux`, `-ade`. |
| **Fonética** | 2–4 sílabas, consonante inicial fuerte, raíz temática (animal/elemento) + sufijo de marca, máx. 5 sílabas. |

Prompt tipo para Gemini: *"Genera una criatura del arquetipo `{id}` con elemento `{tipo}`, tema `{tema natural}`
y `{n}` etapas evolutivas. Nombre: 2–4 sílabas con sufijo `{sufijo}`. Devuelve JSON con: nombre, categoría,
etapas, tipo, descripción ecológica de 2 líneas."*

## 1. Mapa de arquetipos (catálogo real de ~1.025 especies en 9 generaciones)

| Arquetipo | Estructura | Cantidad en catálogo real | Popularidad colecc. (1–5) | Por qué se colecciona |
| :--- | :--- | :---: | :---: | :--- |
| Trío Inicial de 3 fases | 3 líneas × 3 etapas | 9 tríos (27 líneas) | 5 | Nostalgia de la primera elección |
| Mascota Eléctrica icónica | 1–2 etapas, no evoluciona | 1 línea | 5 | ES la marca; todo promo suyo vende |
| Ave inicial de ruta | 2–3 etapas | ~9 líneas | 2 | Nostalgia suave |
| Roedor/Mamífero inicial | 2 etapas | 12–15 líneas | 2 | Relleno carismático; shiny |
| Insecto inicial (larva→pupa→adulto) | 3 etapas | 12–16 líneas | 1 | Completismo |
| Pseudo-Legendaria Dracónica | 3 etapas, stats élite | 15–20 líneas | 4 | Poder + diseño imponente |
| Fósiles | 2 etapas + activador | 15–20 líneas | 3 | Estética única, lore de museo |
| Evolución Ramificada tipo hub | 1 núcleo + 3–8 ramas | 5–6 núcleos | 5 | "Set dentro del set" |
| Legendarios de Portada (dúo) | sin evolución | 18 especies | 5 | Chase absoluto del año |
| Trío Legendario | sin evolución | 9–12 tríos | 4 | Completismo + lore |
| Míticos adorables | sin evolución, por evento | 20–24 | 4 | Escasez por distribución |
| Bebés (pre-evo retroactiva) | bebé→base | 25–30 | 2 | Monería |
| Formas Regionales | espejo de línea existente | 70–90 | 3 | Rediseño de favoritos |
| Ultraentes / Paradoja | sin evo / 2 etapas | 20–30 | 4 | Estética orgánica vs robótica |
| Mascota de Equipo Villano | 1–2 etapas | 10–16 | 2 | Fandom del equipo |
| Humanoides Populares | 1–3 etapas | 40–60 | 4 | Fandom de personaje; alt-arts top |
| Guardianes Menores/Cósmicos | sin evolución | 30–40 | 3 | Completismo legendario |
| Relleno de Ruta | 1–2 etapas | 250–350 | 1 | Solo completismo; commons |

Distribución por generaciones (referencia): 151 / 100 / 135 / 107 / 156 / 72 / 88 / 89 / ~127.

## 2. Set 01 Dekimon — Versión DEMO (45 criaturas)

| Arquetipo | Cartas | Nota |
| :--- | :---: | :--- |
| Trío Inicial (3 líneas completas) | 9 | los 3 elementos temáticos |
| Mascota icónica + variocolor | 2 | |
| Ave de ruta (3 etapas) | 3 | |
| Roedor de ruta (2 etapas) | 2 | |
| Insecto (3 etapas) | 3 | |
| Pseudo-legendaria (teaser: base+media) | 2 | la final llega en el set completo |
| Fósil (1 línea de 2) | 2 | |
| Hub ramificado (núcleo + 3 ramas) | 4 | |
| Dúo de portada | 2 | |
| Mítico adorable | 1 | |
| Formas regionales | 2 | variantes de favoritos del demo |
| Fauna de ruta (filler) | 13 | cubre todos los tipos |
| **Total** | **45** | |

Tipos elementales (45): Agua 7 · Planta 6 · Fuego 5 · Incoloro 5 · Rayo 4 · Psíquico 4 · Lucha 4 · Oscuridad 4 · Metálico 3 · Dragón 3.

## 3. Set 01 Dekimon — Set COMPLETO (150 cartas)

**Base numerado: 135 + Secretas: 15 (numeradas 136–150) = 150 total.**

| Bloque | Cartas | Composición |
| :--- | :---: | :--- |
| Criaturas | 95 | 18 arquetipos: iniciales 9, mascota 3, aves 3, roedores 3, insectos 4, pseudo 6, fósiles 5, hub 6, dúo portada 2, trío legendario 3, míticos 2, bebés 2, regionales 6, paradoja 6, villano 3, humanoides 5, guardianes 3, filler 26 |
| Entrenadores | 37 | Objeto 16 (incluye 1 ACE SPEC), Partidario 11, Herramienta 6, Estadio 4 |
| Energía Especial | 3 | |
| Secretas | 15 | 8 IR + 4 SAR + 2 HR + 1 ACE SPEC |

Tipos de las 95 criaturas: Agua 15 · Planta 13 · Incoloro 11 · Fuego 10 · Rayo 9 · Psíquico 9 · Lucha 9 · Oscuridad 8 · Metálico 6 · Dragón 5.

**Distribución de rarezas (150):** Común 40 · Poco común 32 · Rara 20 · Doble Rara 25 · Ultra Rara 18 · IR 8 · SAR 4 · HR 2 · ACE SPEC 1.

**Nombres de mecánica sugeridos para Dekimon:** 2 premios → `Dekimon X` / `Dekimon Omega`; 3 premios → `X ULTRA` / `Deka-Omega`; item único → `RELIC SPEC`; patrón foil máximo → `Patrón Captura Suprema`.

## 4. Esquema relacional SQLite (listo para ejecutar)

```sql
CREATE TABLE eras (
  id INTEGER PRIMARY KEY,
  slug TEXT UNIQUE NOT NULL,
  label TEXT NOT NULL,
  years_start INTEGER,
  years_end INTEGER,
  iconic_mechanics TEXT            -- JSON array
);

CREATE TABLE sets (
  id INTEGER PRIMARY KEY,
  era_id INTEGER NOT NULL REFERENCES eras(id),
  slug TEXT UNIQUE NOT NULL,
  name TEXT NOT NULL,
  category TEXT NOT NULL CHECK(category IN ('base_generation','main_expansion','special_set','mini_set','anniversary','promo')),
  release_date TEXT,
  cards_numbered INTEGER,
  cards_total INTEGER,
  cards_per_pack INTEGER,
  pack_format TEXT,                -- 'EN_standard','EN_special','JP_standard','JP_high_class'
  regulation_mark TEXT,
  set_code TEXT
);

CREATE TABLE sealed_products (
  id INTEGER PRIMARY KEY,
  set_id INTEGER REFERENCES sets(id),
  product_type TEXT NOT NULL,      -- 'booster','booster_bundle','booster_box','blister','tin','etb','upc',...
  packs INTEGER,
  msrp_usd REAL,
  street_price_multiplier REAL DEFAULT 1.0,
  release_date TEXT
);

CREATE TABLE rarities (
  id INTEGER PRIMARY KEY,
  slug TEXT UNIQUE NOT NULL,
  code TEXT,
  printed_symbol TEXT,
  catalog_code TEXT,
  collector_tier INTEGER CHECK(collector_tier BETWEEN 1 AND 5),
  per_set_min INTEGER,
  per_set_max INTEGER
);

CREATE TABLE finishes (
  id INTEGER PRIMARY KEY,
  slug TEXT UNIQUE NOT NULL,
  label TEXT,
  collector_tier INTEGER
);

CREATE TABLE creature_archetypes (
  id INTEGER PRIMARY KEY,
  slug TEXT UNIQUE NOT NULL,
  label TEXT NOT NULL,
  description TEXT,
  typical_types TEXT,              -- JSON array de elemental_types.slug
  evolution_structure TEXT,
  catalog_count_min INTEGER,
  catalog_count_max INTEGER,
  collector_popularity INTEGER CHECK(collector_popularity BETWEEN 1 AND 5),
  why_collected TEXT
);

CREATE TABLE elemental_types (
  id INTEGER PRIMARY KEY,
  slug TEXT UNIQUE NOT NULL,
  code TEXT,
  label TEXT,
  status TEXT DEFAULT 'active',    -- 'active' | 'retired'
  has_basic_energy INTEGER DEFAULT 1
);

CREATE TABLE cards (
  id INTEGER PRIMARY KEY,
  set_id INTEGER NOT NULL REFERENCES sets(id),
  collector_number TEXT NOT NULL,  -- '001'..'150'
  is_secret INTEGER DEFAULT 0,
  supertype TEXT NOT NULL CHECK(supertype IN ('creature','trainer','energy')),
  subtypes TEXT,                   -- JSON array
  name TEXT NOT NULL,
  hp INTEGER,
  element_type_id INTEGER REFERENCES elemental_types(id),
  stage TEXT,                      -- 'basic','stage_1','stage_2'
  evolves_from_card_id INTEGER REFERENCES cards(id),
  rarity_id INTEGER REFERENCES rarities(id),
  finish_id INTEGER REFERENCES finishes(id),
  attacks TEXT,                    -- JSON array {name,cost[],damage,modifier,text}
  abilities TEXT,                  -- JSON array
  rules_text TEXT,
  rule_box TEXT,
  weakness TEXT,                   -- JSON {type, multiplier}
  resistance TEXT,                 -- JSON {type, value}
  retreat_cost INTEGER DEFAULT 0,
  illustrator TEXT,
  regulation_mark TEXT,
  art_layout TEXT,                 -- 'standard_box','full_art','illustration_full_bleed'
  image_front TEXT,
  image_back TEXT
);

-- relación m:n opcional (una carta puede mezclar arquetipos)
CREATE TABLE card_archetypes (
  card_id INTEGER NOT NULL REFERENCES cards(id),
  archetype_id INTEGER NOT NULL REFERENCES creature_archetypes(id),
  PRIMARY KEY (card_id, archetype_id)
);

CREATE INDEX idx_cards_set ON cards(set_id);
CREATE INDEX idx_cards_rarity ON cards(rarity_id);
CREATE INDEX idx_cards_archetype ON card_archetypes(archetype_id);
CREATE INDEX idx_sets_era ON sets(era_id);
```

## Fuentes

- Síntesis estructural propia del catálogo histórico (~1.025 especies, 9 generaciones).
- Fases 1–3 de esta misma investigación (`research/tcg/01..03`).
