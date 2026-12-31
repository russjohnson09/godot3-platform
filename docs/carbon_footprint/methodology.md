# Methodology

Token counts are measured (see `usage.md`). The unknown is joules per
token, which depends on unpublished model sizes and serving configs.
Three scenarios bracket it.

## Energy model

`E = (fresh_in x J_in + output x J_out + cache_read x J_cache) / 3.6e6 kWh`

Per-token coefficients in J/token (low / mid / high):

| Model class | Models | J_in | J_out |
|---|---|---|---|
| Mid-size (~70-120B) | swe-2-flash-medium, swe-2-medium, swe-2-1-medium, compactor | 0.12 / 0.20 / 0.30 | 0.15 / 0.25 / 0.40 |
| Frontier (~250B+) | swe-2-high | 0.35 / 0.50 / 0.70 | 0.45 / 0.65 / 1.00 |
| Large MoE | deepseek-v4-flash-high | 0.15 / 0.25 / 0.35 | 0.20 / 0.35 / 0.50 |
| Cache-read (any) | - | 0.02 / 0.08 / 0.20 | - |

## Where the coefficients come from

- arXiv 2607.26571 ("From Tokens to Watt-hours"): ~3.1 mJ per parameter
  per token at ~45% MFU - 70B model = 218 mJ/output token, 120B = 374 mJ.
  Linear scaling gives the class coefficients above.
- Joule (Cell, S2542-4351(26)00114-5): median 0.31 Wh/query for >200B
  frontier models in production serving; ~3.9 Wh for long test-time
  queries - consistent with agentic requests being 10-100x a chat query.
- Zenodo 10.5281/zenodo.24014979: measured H100/H200/B200 board energy.
  Batch load cuts per-token energy 4.9-62x (median 30x); a request with a
  16k-token cached prefix uses 1.5-6x less energy than uncached.

## The dominant uncertainty: cache-read tokens

Cache-read tokens skip recompute (KV reuse) but still cost attention +
memory bandwidth during decode. The Zenodo cached-prefix result bounds
marginal cost at roughly 5-30% of a fresh input token. Applied to 5.3B
tokens this is 30-295 kWh - it alone sets the scenario spread. If the
provider evicts KV between turns and re-prefills, cost approaches the
fresh-input rate and the high scenario is closer to truth.

## CO2e conversion

`CO2e = E x PUE x grid_intensity`

- PUE 1.15 (modern datacenter)
- Grid intensity 0.4 kg CO2e/kWh (rough US average; range ~0.2 clean
  hydro region to ~0.65 coal-heavy). Provider region is unknown.

## Excluded / minor

- Local PC marginal draw: ~50 W x 103 h = ~5 kWh (~2 kg CO2e); the
  machine is mostly on anyway.
- Embodied hardware emissions: add ~10-20% for a rough total.
- Network transfer: negligible at this scale.
