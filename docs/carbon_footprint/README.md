# Carbon Footprint

Estimate of the CO2e footprint of Devin CLI usage, derived from measured
per-request token data in the local sessions database.

## Headline

11 days of use (2026-12-18 -> 2026-12-29, 99 sessions):

- Energy: ~40-320 kWh, midpoint ~135 kWh
- CO2e: ~18-150 kg, midpoint ~62 kg
- Sustained pace: ~110-875 kWh/month -> ~50-400 kg CO2e/month

The range is wide because model sizes and serving efficiency are
unpublished; see `methodology.md` for assumptions and `results.md` for
the full breakdown.

## Files

| File | Contents |
|---|---|
| `usage.md` | Measured token/session data, reproduction steps |
| `methodology.md` | Energy model, coefficients, sources |
| `results.md` | Scenario math, CO2e figures, comparisons, caveats |

## Refresh

Run `./scripts/carbon-report.sh` to re-aggregate usage from the live
sessions DB, then re-apply the coefficients in `methodology.md`.
