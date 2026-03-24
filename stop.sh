#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
if [[ -f "$SCRIPT_DIR/package.json" ]]; then
  ROOT_DIR="$SCRIPT_DIR"
else
  ROOT_DIR="$(dirname "$SCRIPT_DIR")"
fi

NEO4J_VERSION="5.15.0"
NEO4J_HOME="$ROOT_DIR/.neo4j/neo4j-community-$NEO4J_VERSION"
PID_DIR="$ROOT_DIR/.pids"

# ── JAVA_HOME from active conda env ───────────────────────────────────────────
if [[ -n "${CONDA_PREFIX:-}" ]] && [[ -x "$CONDA_PREFIX/lib/jvm/bin/java" ]]; then
  export JAVA_HOME="$CONDA_PREFIX/lib/jvm"
  export PATH="$JAVA_HOME/bin:$PATH"
fi

echo ""
echo "=========================================="
echo "  MiroShark Stopping"
echo "=========================================="

# ── Stop frontend + backend ───────────────────────────────────────────────────
for svc in frontend backend; do
  PIDFILE="$PID_DIR/$svc.pid"
  if [[ -f "$PIDFILE" ]]; then
    PID=$(cat "$PIDFILE")
    if kill "$PID" 2>/dev/null; then
      echo "✅  $svc stopped (PID $PID)"
    else
      echo "⚠️   $svc was not running (PID $PID)"
    fi
    rm -f "$PIDFILE"
  else
    echo "⚠️   No PID file for $svc — skipping"
  fi
done

# ── Stop Neo4j ────────────────────────────────────────────────────────────────
NEO4J_PID_FILE="$NEO4J_HOME/run/neo4j.pid"
if [[ -n "${JAVA_HOME:-}" ]] && [[ -x "$NEO4J_HOME/bin/neo4j" ]]; then
  "$NEO4J_HOME/bin/neo4j" stop && echo "✅  Neo4j stopped"
elif [[ -f "$NEO4J_PID_FILE" ]]; then
  kill "$(cat "$NEO4J_PID_FILE")" 2>/dev/null && echo "✅  Neo4j stopped (via PID file)"
  rm -f "$NEO4J_PID_FILE"
else
  pkill -f "neo4j" 2>/dev/null && echo "✅  Neo4j stopped (via pkill)" || echo "⚠️   Neo4j not running"
fi

echo "=========================================="
echo "  MiroShark stopped."
echo "=========================================="
