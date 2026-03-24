#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
if [[ -f "$SCRIPT_DIR/package.json" ]]; then
  ROOT_DIR="$SCRIPT_DIR"
else
  ROOT_DIR="$(dirname "$SCRIPT_DIR")"
fi

NEO4J_VERSION="5.15.0"
NEO4J_DIR="$ROOT_DIR/.neo4j"
NEO4J_HOME="$NEO4J_DIR/neo4j-community-$NEO4J_VERSION"
NEO4J_TARBALL="neo4j-community-$NEO4J_VERSION-unix.tar.gz"
NEO4J_DOWNLOAD_URL="https://dist.neo4j.org/$NEO4J_TARBALL"

echo ""
echo "=========================================="
echo "  MiroShark Setup"
echo "  Root: $ROOT_DIR"
echo "=========================================="

# ── 1. Guard: conda env must be active ────────────────────────────────────────
if [[ -z "${CONDA_PREFIX:-}" ]]; then
  echo "❌  conda env not active."
  echo "    Run: conda activate miroshark"
  exit 1
fi
echo "✅  Conda env : $CONDA_PREFIX"

# ── 2. JAVA_HOME from active conda env ────────────────────────────────────────
export JAVA_HOME="$CONDA_PREFIX/lib/jvm"
if [[ ! -x "$JAVA_HOME/bin/java" ]]; then
  echo "❌  Java not found at $JAVA_HOME/bin/java"
  echo "    Run: conda install -n miroshark -c conda-forge openjdk=17"
  exit 1
fi
export PATH="$JAVA_HOME/bin:$PATH"
echo "✅  JAVA_HOME  : $JAVA_HOME"
java -version 2>&1 | head -1

# ── 3. Download Neo4j if not present ──────────────────────────────────────────
if [[ ! -d "$NEO4J_HOME" ]]; then
  echo ""
  echo "📦  Downloading Neo4j $NEO4J_VERSION..."
  mkdir -p "$NEO4J_DIR"
  curl -L --progress-bar "$NEO4J_DOWNLOAD_URL" -o "$NEO4J_DIR/$NEO4J_TARBALL"
  echo "📂  Extracting..."
  tar -xzf "$NEO4J_DIR/$NEO4J_TARBALL" -C "$NEO4J_DIR"
  rm "$NEO4J_DIR/$NEO4J_TARBALL"
  echo "✅  Neo4j extracted to $NEO4J_HOME"
else
  echo "✅  Neo4j already present at $NEO4J_HOME"
fi

# ── 4. Configure Neo4j ────────────────────────────────────────────────────────
NEO4J_CONF="$NEO4J_HOME/conf/neo4j.conf"
if ! grep -q "# MiroShark config" "$NEO4J_CONF" 2>/dev/null; then
  {
    echo ""
    echo "# MiroShark config"
    echo "server.bolt.listen_address=:7687"
    echo "server.http.listen_address=:7474"
    echo "server.memory.heap.initial_size=512m"
    echo "server.memory.heap.max_size=1G"
  } >> "$NEO4J_CONF"
  echo "✅  Neo4j conf updated"
fi
"$NEO4J_HOME/bin/neo4j-admin" dbms set-initial-password miroshark 2>/dev/null || true
echo "✅  Neo4j password set: miroshark"

# ── 5. Create .env if missing ─────────────────────────────────────────────────
if [[ ! -f "$ROOT_DIR/.env" ]]; then
  if [[ -f "$ROOT_DIR/.env.example" ]]; then
    cp "$ROOT_DIR/.env.example" "$ROOT_DIR/.env"
    echo "✅  .env created — update provider settings before starting"
  else
    echo "⚠️   No .env.example found — create $ROOT_DIR/.env manually"
  fi
else
  echo "✅  .env already exists"
fi

# ── 6. Create runtime dirs ────────────────────────────────────────────────────
mkdir -p "$ROOT_DIR/logs" "$ROOT_DIR/.pids"
echo "✅  Runtime dirs ready"

# ── 7. Install Node + Python dependencies ─────────────────────────────────────
echo ""
echo "📦  Installing project dependencies..."
cd "$ROOT_DIR"
npm run setup:all

echo ""
echo "=========================================="
echo "  ✅  Setup complete!"
echo ""
echo "  1. Edit .env with your provider settings"
echo "  2. Run: ./start.sh"
echo "=========================================="
