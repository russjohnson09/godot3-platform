# Measured Usage

Source of truth: the Devin CLI local sessions DB at
`$APPDATA/devin/cli/sessions.db` (Windows). Every assistant message
records per-request metrics in `chat_message -> metadata -> metrics`:
`input_tokens`, `output_tokens`, `cache_read_tokens`,
`context_input_tokens` (= input + cache read), `total_time_ms`, `ttft_ms`.
The model is in `metadata -> generation_model`.

## Sessions (as of 2026-12-29)

- 99 sessions, first 2026-12-18, 103.3 session-hours wall time
- All on the local `windsurf` backend - no cloud sandbox VMs to count

## Token usage by model

| Model | Requests | Fresh input | Output | Cache-read | Gen time (s) |
|---|---|---|---|---|---|
| swe-2-flash-medium | 14,404 | 223.0M | 7.0M | 1,063.8M | 78,564 |
| swe-2-high | 8,960 | 15.9M | 5.5M | 932.5M | 60,500 |
| deepseek-v4-flash-high | 5,941 | 12.3M | 2.6M | 3,232.1M | 13,757 |
| swe-2-1-medium | 882 | 3.9M | 0.5M | 78.8M | 13,216 |
| swe-2-medium | 56 | 0.3M | 0.04M | 1.6M | 359 |
| compactor | 3 | 0.5M | 0.02M | 0 | 158 |
| **Total** | **30,237** | **255.8M** | **15.6M** | **5,308.7M** | **166,554** |

Notes:

- Agentic coding re-sends the conversation every request, so cache-read
  dominates (5.3B tokens, avg ~175k context/request) while fresh input is
  what was actually prefilled each turn (~8.5k/request).
- `gen_secs` is request latency, not dedicated GPU occupancy - used only
  as a cross-check, not as the energy basis.

## Reproduce

```
./scripts/carbon-report.sh                 # uses $APPDATA/devin/cli/sessions.db
./scripts/carbon-report.sh /path/to/db     # explicit path
```

Requires `sqlite3` on PATH.
