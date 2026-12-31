# Results

Period: 2026-12-18 -> 2026-12-29 (11 days). Data: `usage.md`.
Model: `methodology.md`.

## Energy by scenario

| Component | Low | Mid | High |
|---|---|---|---|
| Fresh input (mid-size models) | 7.6 kWh | 12.7 kWh | 19.0 kWh |
| Output (mid-size models) | 0.3 kWh | 0.5 kWh | 0.8 kWh |
| Fresh input + output (swe-2-high) | 2.2 kWh | 3.2 kWh | 4.6 kWh |
| Fresh input + output (deepseek) | 0.7 kWh | 1.1 kWh | 1.6 kWh |
| Cache-read tokens (5.3B) | 29.5 kWh | 118.0 kWh | 295.0 kWh |
| **Total** | **~40 kWh** | **~135 kWh** | **~320 kWh** |

Cache-read treatment dominates the spread - see `methodology.md`.

## CO2e (PUE 1.15, 0.4 kg CO2e/kWh)

| | 11 days | Monthly pace |
|---|---|---|
| Low | ~18 kg | ~50 kg |
| Mid | ~62 kg | ~170 kg |
| High | ~148 kg | ~400 kg |

## For scale (mid estimate)

- ~62 kg = ~155 miles driven in an average gas car (~0.4 kg CO2e/mile)
- Monthly pace ~370 kWh is ~40% of a US household's electricity use
- One transatlantic round-trip flight (~1,600 kg) = ~9-26 months of use

## Consistency check

~135 kWh of datacenter electricity costs roughly $15-30/month at
industrial rates - plausible against a $20/month subscription, which
suggests the mid scenario is not wildly off.

## Caveats

- Model sizes are unpublished; class guesses could be off 2-3x either way
- Serving cluster region/grid mix unknown (0.2-0.65 kg CO2e/kWh range)
- Cache-read accounting is the single biggest unknown (5x spread)
- Local PC marginal draw adds ~2 kg CO2e; embodied hardware ~10-20%
