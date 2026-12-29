#!/usr/bin/env bash
# Prints Devin CLI usage stats from the local sessions DB.
# Input for the carbon footprint estimate - see docs/carbon_footprint/.
#
# Usage: ./scripts/carbon-report.sh [path-to-sessions.db]
set -uo pipefail

DB="${1:-${DEVIN_SESSIONS_DB:-$APPDATA/devin/cli/sessions.db}}"

if [ ! -f "$DB" ]; then
  echo "sessions DB not found: $DB" >&2
  exit 1
fi

echo "== Sessions =="
sqlite3 -header -column "$DB" "
SELECT COUNT(*) AS sessions,
       datetime(MIN(created_at),'unixepoch') AS first_session,
       datetime(MAX(last_activity_at),'unixepoch') AS last_activity,
       ROUND(SUM(last_activity_at - created_at)/3600.0, 1) AS session_hours
FROM sessions WHERE hidden = 0;
"

echo ""
echo "== Token usage by model =="
sqlite3 -header -column "$DB" "
SELECT
  json_extract(chat_message,'$.metadata.generation_model') AS model,
  COUNT(*) AS requests,
  SUM(CAST(json_extract(chat_message,'$.metadata.metrics.input_tokens') AS REAL)) AS fresh_input_tokens,
  SUM(CAST(json_extract(chat_message,'$.metadata.metrics.output_tokens') AS REAL)) AS output_tokens,
  SUM(CAST(json_extract(chat_message,'$.metadata.metrics.cache_read_tokens') AS REAL)) AS cache_read_tokens,
  ROUND(SUM(CAST(json_extract(chat_message,'$.metadata.metrics.total_time_ms') AS REAL))/1000.0) AS gen_secs
FROM message_nodes
WHERE json_valid(chat_message)
  AND json_extract(chat_message,'$.role') = 'assistant'
  AND json_extract(chat_message,'$.metadata.metrics.output_tokens') IS NOT NULL
GROUP BY 1 ORDER BY 5 DESC;
"
