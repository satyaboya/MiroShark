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
LOG_DIR="$ROOT_DIR/logs"
mkdir -p "$PID_DIR" "$LOG_DIR"

# ── 1. Guard: conda env must be active ────────────────────────────────────────
if [[ -z "${CONDA_PREFIX:-}" ]]; then
  echo "❌  conda env not active."
  echo "    Run: conda activate miroshark"
  exit 1
fi

# ── 2. JAVA_HOME from active conda env ────────────────────────────────────────
export JAVA_HOME="$CONDA_PREFIX/lib/jvm"
if [[ ! -x "$JAVA_HOME/bin/java" ]]; then
  echo "❌  Java not found at $JAVA_HOME/bin/java"
  echo "    Run: conda install -n miroshark -c conda-forge openjdk=17"
  exit 1
fi
export PATH="$JAVA_HOME/bin:$PATH"

echo ""
echo "=========================================="
echo "  🦈  MiroShark Starting"
echo "  Root: $ROOT_DIR"
echo "  Java: $JAVA_HOME"
echo "=========================================="

# ── 3. Start Neo4j ────────────────────────────────────────────────────────────
echo ""
echo "🔷  Starting Neo4j..."
"$NEO4J_HOME/bin/neo4j" start

echo "⏳  Waiting for Neo4j on bolt://localhost:7687 ..."
for i in {1..30}; do
  if "$NEO4J_HOME/bin/cypher-shell" \
       -u neo4j -p miroshark "RETURN 1 AS ok" > /dev/null 2>&1; then
    echo "✅  Neo4j is ready"
    break
  fi
  sleep 2
  if [[ $i -eq 30 ]]; then
    echo "❌  Neo4j did not start in 60s."
    echo "    Check: $NEO4J_HOME/logs/neo4j.log"
    exit 1
  fi
done

# ── 4. Start Backend ──────────────────────────────────────────────────────────
echo ""
echo "🔷  Starting backend (Flask :5001)..."
cd "$ROOT_DIR"
nohup npm run backend > "$LOG_DIR/backend.log" 2>&1 &
echo $! > "$PID_DIR/backend.pid"
echo "✅  Backend PID: $(cat "$PID_DIR/backend.pid")  →  logs/backend.log"

# ── 5. Start Frontend ─────────────────────────────────────────────────────────
echo ""
echo "🔷  Starting frontend (Vite :3000)..."
nohup npm run frontend > "$LOG_DIR/frontend.log" 2>&1 &
echo $! > "$PID_DIR/frontend.pid"
echo "✅  Frontend PID: $(cat "$PID_DIR/frontend.pid")  →  logs/frontend.log"

echo ""
echo "=========================================="
echo "  🦈  MiroShark is running!"
echo ""
echo "  UI      →  http://localhost:3000"
echo "  API     →  http://localhost:5001"
echo "  Neo4j   →  http://localhost:7474"
echo ""
echo "  Logs:"
echo "    tail -f logs/backend.log"
echo "    tail -f logs/frontend.log"
echo "    tail -f .neo4j/neo4j-community-5.15.0/logs/neo4j.log"
echo ""
echo "  Stop:  ./stop.sh"
echo "=========================================="
