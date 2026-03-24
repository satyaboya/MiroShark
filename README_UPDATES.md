# MiroShark — Local AI Social Simulation Engine

> **Fork of [aaronjmars/MiroShark](https://github.com/aaronjmars/MiroShark)**  
> Modified to run fully locally on Apple Silicon (M-series) using oMLX + conda — zero Docker, zero cloud dependency.

---

## What Changed From Original

| Area | Original | This Fork |
|---|---|---|
| LLM backend | Ollama only | Provider-agnostic: oMLX or Ollama via `.env` |
| Java / Neo4j | Docker | Native tarball inside repo at `.neo4j/` |
| Thinking mode | `<think>` tag stripper only | Full `_strip_thinking()` — handles Qwen3.5 `Thinking Process:` format |
| Config | No `LLM_DISABLE_THINKING` | Added flag, reads from `.env` |
| Python env | None specified | Miniconda env `miroshark` (isolated, openjdk=17 included) |
| Startup | Manual steps | `setup.sh` / `start.sh` / `stop.sh` |
| Switching providers | Code change needed | Edit `.env` only |
| Neo4j heap settings | Deprecated keys | Updated to `server.memory.heap.*` |

---

## Architecture

```
YOUR MACBOOK (Apple Silicon)
│
├── conda env: miroshark
│   ├── Python 3.11
│   ├── Node 20
│   └── OpenJDK 17  ← used by Neo4j (no system Java needed)
│
├── Vite/Vue3 Frontend          :3000
├── Flask Backend               :5001
├── Neo4j Community 5.15.0      :7474 / bolt :7687
│   └── stored at: MiroShark/.neo4j/   (inside repo, gitignored)
│
└── oMLX (native Apple Silicon) :8000
    ├── LLM:   Qwen3.5-35B-A3B-4bit
    ├── Smart: Qwen3.5-35B-A3B-4bit
    └── Embed: nomicai-modernbert-embed-base-4bit
```

---

## Prerequisites

| Requirement | Notes |
|---|---|
| Apple Silicon Mac (M1/M2/M3) | Intel untested |
| [Miniconda](https://docs.conda.io/en/latest/miniconda.html) | For isolated Python + Java env |
| oMLX running on `:8000` | Or swap to Ollama — see Provider Switching below |
| Models loaded in oMLX | `Qwen3.5-35B-A3B-4bit` + `nomicai-modernbert-embed-base-4bit` |

---

## First-Time Setup

```bash
# 1. Clone the repo
git clone <your-fork-url>
cd MiroShark

# 2. Create and activate conda env (installs Python 3.11, Node 20, OpenJDK 17)
conda env create -f environment.yml
conda activate miroshark

# 3. Run setup (downloads Neo4j, installs npm + Python deps, creates .env)
chmod +x setup.sh start.sh stop.sh
./setup.sh

# 4. Edit .env with your provider settings (see .env Reference below)
nano .env   # or: code .env
```

---

## Every Day — Starting the App

```bash
conda activate miroshark
cd /path/to/MiroShark
./start.sh
```

Open: [**http://localhost:3000**](http://localhost:3000)

---

## Stopping

```bash
./stop.sh
```

---

## Live Logs

```bash
# All services at once
tail -f logs/backend.log \
        logs/frontend.log \
        .neo4j/neo4j-community-5.15.0/logs/neo4j.log

# Backend only (most useful)
tail -f logs/backend.log
```

---

## Health Check

```bash
lsof -i :3000 | grep LISTEN && echo "✅ Frontend" || echo "❌ Frontend down"
lsof -i :5001 | grep LISTEN && echo "✅ Backend"  || echo "❌ Backend down"
lsof -i :7474 | grep LISTEN && echo "✅ Neo4j"    || echo "❌ Neo4j down"
lsof -i :8000 | grep LISTEN && echo "✅ oMLX"     || echo "❌ oMLX down"
```

---

## Provider Switching (oMLX ↔ Ollama)

Edit `.env` — change these values:

```env
# oMLX (current default)
LLM_API_KEY=omlx
LLM_BASE_URL=http://127.0.0.1:8000/v1
LLM_MODEL_NAME=Qwen3.5-35B-A3B-4bit
LLM_DISABLE_THINKING=true
EMBEDDING_PROVIDER=openai
EMBEDDING_MODEL=nomicai-modernbert-embed-base-4bit
EMBEDDING_API_KEY=omlx
EMBEDDING_BASE_URL=http://127.0.0.1:8000

# Ollama (swap to this)
# LLM_API_KEY=ollama
# LLM_BASE_URL=http://127.0.0.1:11434/v1
# LLM_MODEL_NAME=qwen2.5:14b
# LLM_DISABLE_THINKING=false
# EMBEDDING_PROVIDER=ollama
# EMBEDDING_MODEL=nomic-embed-text
# EMBEDDING_API_KEY=
# EMBEDDING_BASE_URL=http://127.0.0.1:11434
```

Then: `./stop.sh && ./start.sh`

---

## Key Code Changes

### `backend/app/config.py`
Added after `LLM_MODEL_NAME`:
```python
LLM_DISABLE_THINKING = os.environ.get('LLM_DISABLE_THINKING', 'false').lower() == 'true'
```

### `backend/app/utils/llm_client.py`
- `_build_extra_body()` — sends `num_ctx` for Ollama, `enable_thinking: false` for oMLX
- `_strip_thinking()` — strips `<think>` tags AND Qwen3.5's `Thinking Process:\n...` preamble
- `chat()` — calls both on every completion

### `neo4j.conf`
Uses `server.memory.heap.*` instead of deprecated `dbms.memory.heap.*`

---

## Neo4j: Reset Corrupted Database

```bash
conda activate miroshark
cd MiroShark
pkill -f "neo4j" 2>/dev/null || true
rm -rf .neo4j/neo4j-community-5.15.0/data
mkdir -p .neo4j/neo4j-community-5.15.0/data
export JAVA_HOME="$CONDA_PREFIX/lib/jvm"
.neo4j/neo4j-community-5.15.0/bin/neo4j-admin dbms set-initial-password miroshark
./start.sh
```

---

## .env Reference

```env
SECRET_KEY=miroshark-secret-key
FLASK_DEBUG=True

LLM_PROVIDER=openai
LLM_API_KEY=omlx
LLM_BASE_URL=http://127.0.0.1:8000/v1
LLM_MODEL_NAME=Qwen3.5-35B-A3B-4bit
LLM_DISABLE_THINKING=true

SMART_PROVIDER=
SMART_API_KEY=
SMART_BASE_URL=
SMART_MODEL_NAME=Qwen3.5-35B-A3B-4bit

EMBEDDING_PROVIDER=openai
EMBEDDING_MODEL=nomicai-modernbert-embed-base-4bit
EMBEDDING_API_KEY=omlx
EMBEDDING_BASE_URL=http://127.0.0.1:8000
EMBEDDING_DIMENSIONS=768

NEO4J_URI=bolt://localhost:7687
NEO4J_USER=neo4j
NEO4J_PASSWORD=miroshark

OASIS_DEFAULT_MAX_ROUNDS=10
REPORT_AGENT_MAX_TOOL_CALLS=5
REPORT_AGENT_MAX_REFLECTION_ROUNDS=2
REPORT_AGENT_TEMPERATURE=0.5
```

---

## Important Rules

- **Always `conda activate miroshark` before any script** — base env has no Java
- **No inline comments in `.env`** — `python-dotenv` breaks on `KEY=value # comment`
- **Neo4j data is ephemeral** — graph rebuilds from uploaded documents each run
- **oMLX must be running** before `./start.sh`
