# FASE 7 — Reglas Reales del Juego y Curvas de Cartas Jugables

> Las reglas probadas de 27 años + las curvas de números (HP/daño) para que las cartas Dekimon
> sean jugables y coherentes. Par de archivos: `07-reglas-juego-cartas-jugables.json`.

## 1. Reglas de mazo y partida (verificadas contra el rulebook oficial)

| Regla | Valor |
| :--- | :--- |
| Mazo | **Exactamente 60 cartas** |
| Copias | Máx. **4 por nombre** (energía básica exenta; `RELIC SPEC` = 1 en todo el mazo) |
| Mano inicial | 7 cartas |
| Cartas de premio | **6** (tomas 1 por KO; las 6 = victoria) |
| Banca | Máx. 5 + 1 activa |
| Mulligan | Sin básica en mano = robar de nuevo; el rival roba 1 por cada mulligan tuyo |

**Estructura del turno:** robar 1 → colocar básicas (ilimitadas) → **1 energía** → evoluciones
(jamás la turno en que se jugó la básica) → 1 retirada pagando coste → **1 partidario** + objetos
ilimitados → 1 ataque → resolución entre turnos.

**Victoria:** 6 premios · rival sin básica inicial · rival sin cartas que robar.

## 2. Condiciones especiales (5, verificadas)

| Condición | Efecto | Recuperación |
| :--- | :--- | :--- |
| Dormido | No ataca ni retrocede | Moneda al final de tu turno: cara despierta |
| Paralizado | No ataca ni retrocede | Se cura al final del turno afectado |
| Confuso | Atacar = moneda; sello = 30 a sí misma y fallo | Curación/evo/retirada |
| Quemado | Daño entre turnos (20) + moneda para sanar | Moneda o curación |
| Envenenado | Daño entre turnos (10) | Curación |

Reglas clave: **dormido/paralizado/confuso son excluyentes entre sí** (gana la última); **quemado y
envenenado coexisten** con todo; evolucionar o retirarse **cura** todas las condiciones.
Daño: múltiplos de 10 · debilidad ×2 (una vez) · resistencia -30.

## 3. Power creep real (datos verificados)

| Era | PS promedio | Techo PS |
| :--- | :---: | :---: |
| Clásica 1999–2003 | **~72** | 120 |
| EX 2003–2014 | — | 200 (mecánica ex) |
| XY 2013–2016 | — | 230 |
| SWSH 2019–2023 | — | 300+ (VMAX) |
| SV 2023–2025 | **~230** | 30–380 |

**Lección:** el promedio se triplicó en 25 años; cada mecánica de era añade +20% a +70% de PS sobre
su equivalente normal; el techo sube **una vez por era**. *Dekimon Año 1 ya nace en la curva moderna
(30–380 PS) — ver rangos por etapa en el JSON.*

## 4. Taxonomía funcional de Entrenadores (para diseñar los 37 del Set 01)

| Rol | % típico | Patrón |
| :--- | :---: | :--- |
| Robo | 20–30% | descarta algo → roba 2–4 |
| Búsqueda | 20–30% | descarta X → busca lo que quieras |
| Aceleración | 8–15% | energía extra desde mano/descarte/banca |
| Movilidad / Curación / Protección / Disrupción / Recuperación / Tecnología | resto | 5–12% cada uno |

Robo + Búsqueda ≈ la mitad de cualquier set. `RELIC SPEC` = 1 por set. Energías especiales:
1–3 por set (multicolor, doble, de efecto, condicional).

**Traducción Dekimon:** copiar la estructura reglaria al 90% (está probada 27 años); diferenciarse en
nombres de condiciones, retirada más visible como decisión, y un modo rápido de 5 premios para móvil.
