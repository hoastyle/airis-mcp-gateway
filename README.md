# AIRIS MCP Gateway

<p align="center">
  <img src="./assets/demo.gif" width="720" alt="AIRIS MCP Gateway Demo" />
</p>

One command to add 60+ AI tools to Claude Code. No config, no setup, just works.

## Quick Start

```bash
# 1. Clone and start
git clone https://github.com/agiletec-inc/airis-mcp-gateway.git
cd airis-mcp-gateway
docker compose up -d

# 2. Register with Claude Code
claude mcp add --scope user --transport sse airis-mcp-gateway http://localhost:9400/sse
```

Done! You now have access to 60+ tools via **Dynamic MCP** - a token-efficient way to access all tools.

## Dynamic MCP (Default)

Instead of exposing all 60+ tools directly (which bloats context), Dynamic MCP exposes only 3 meta-tools:

| Meta-Tool | Description |
|-----------|-------------|
| `airis-find` | Search for tools by name, description, or server |
| `airis-exec` | Execute any tool by `server:tool_name` |
| `airis-schema` | Get full input schema for a tool |

### How It Works

```
User: "Save this note about the meeting"

Claude: [calls airis-find query="memory"]
→ memory:create_entities, memory:search_entities, ...

Claude: [calls airis-schema tool="memory:create_entities"]
→ { "entities": [...], "relations": [...] }

Claude: [calls airis-exec tool="memory:create_entities" arguments={...}]
→ Done!
```

### Token Savings

```
Traditional: 60 tools × ~700 tokens = ~42,000 tokens
Dynamic MCP: 3 tools × ~200 tokens = ~600 tokens (98% reduction)
```

### Disable Dynamic MCP

If you prefer all tools exposed directly (legacy mode):

```bash
DYNAMIC_MCP=false docker compose up -d
```

## Default Enabled Servers

| Server | Runner | Mode | Description |
|--------|--------|------|-------------|
| **airis-agent** | uvx | HOT | Confidence check, deep research, repo indexing |
| **context7** | npx | COLD | Library documentation lookup |
| **fetch** | uvx | COLD | Web page fetching as markdown |
| **memory** | npx | HOT | Knowledge graph (entities, relations) |
| **sequential-thinking** | npx | COLD | Step-by-step reasoning |
| **serena** | mcp-remote | COLD | Semantic code retrieval and editing |
| **tavily** | npx | COLD | Web search (requires `TAVILY_API_KEY`) |
| **playwright** | npx | COLD | Browser automation |
| **magic** | npx | COLD | UI component generation |
| **morphllm** | npx | COLD | Code editing with warpgrep |
| **chrome-devtools** | npx | COLD | Chrome debugging |
| **airis-mcp-gateway-control** | node | HOT | Gateway management tools |
| **airis-commands** | node | HOT | Config and profile management |

**HOT**: Always running, immediate response
**COLD**: Start on-demand, auto-terminate when idle

## Architecture

```
Claude Code / Cursor / Zed
    │
    ▼ SSE (http://localhost:9400/sse)
┌─────────────────────────────────────────────────────────┐
│  FastAPI Hybrid MCP Multiplexer (port 9400)             │
│                                                         │
│  ┌─────────────────────────────────────────────────┐    │
│  │  Docker Gateway (9390)                          │    │
│  │  └─ mindbase, time (via catalog)                │    │
│  └─────────────────────────────────────────────────┘    │
│                                                         │
│  ┌─────────────────────────────────────────────────┐    │
│  │  ProcessManager (Lazy start + idle-kill)        │    │
│  │  ├─ airis-agent (uvx)       HOT                 │    │
│  │  ├─ memory (npx)            HOT                 │    │
│  │  ├─ gateway-control (node)  HOT                 │    │
│  │  ├─ airis-commands (node)   HOT                 │    │
│  │  ├─ context7 (npx)          COLD                │    │
│  │  ├─ fetch (uvx)             COLD                │    │
│  │  ├─ sequential-thinking     COLD                │    │
│  │  ├─ serena (mcp-remote)     COLD                │    │
│  │  ├─ tavily (npx)            COLD                │    │
│  │  ├─ playwright (npx)        COLD                │    │
│  │  ├─ magic (npx)             COLD                │    │
│  │  ├─ morphllm (npx)          COLD                │    │
│  │  └─ chrome-devtools (npx)   COLD                │    │
│  └─────────────────────────────────────────────────┘    │
│                                                         │
│  ┌─────────────────────────────────────────────────┐    │
│  │  PostgreSQL + pgvector (mindbase storage)       │    │
│  └─────────────────────────────────────────────────┘    │
└─────────────────────────────────────────────────────────┘
```

## Configuration

### Enable/Disable Servers

Edit `mcp-config.json`:

```json
{
  "mcpServers": {
    "memory": {
      "command": "npx",
      "args": ["-y", "@modelcontextprotocol/server-memory"],
      "enabled": true,
      "mode": "hot"
    },
    "fetch": {
      "command": "uvx",
      "args": ["mcp-server-fetch"],
      "enabled": true,
      "mode": "cold"
    }
  }
}
```

Then restart:

```bash
docker compose restart api
```

### API Endpoints

| Endpoint | Description |
|----------|-------------|
| `/sse` | SSE endpoint for Claude Code |
| `/health` | Health check |
| `/api/tools/combined` | All tools from all sources |
| `/api/tools/status` | Server status overview |
| `/process/servers` | List process servers |
| `/metrics` | Prometheus metrics |

## Commands

All commands are managed via [go-task](https://taskfile.dev). Enter the development shell first:

```bash
devbox shell              # Enter dev environment (or use direnv)
task --list-all           # Show all available tasks
```

### Common Tasks

```bash
task docker:up            # Start the stack
task docker:down          # Stop the stack
task docker:logs          # Follow API logs
task docker:restart       # Restart API container
task test:e2e             # Run end-to-end tests
task status               # Quick health check
```

### All Task Namespaces

| Namespace | Description |
|-----------|-------------|
| `docker:*` | Container lifecycle (up, down, logs, shell, clean) |
| `dev:*` | Development mode with hot reload |
| `build:*` | MCP server builds (pnpm/esbuild) |
| `test:*` | Health checks and e2e tests |

## Development

### Prerequisites

Install [Devbox](https://www.jetify.com/devbox) for a reproducible dev environment:

```bash
curl -fsSL https://get.jetify.com/devbox | bash
```

### Why Devbox + go-task?

This project uses Devbox and go-task to solve common development pain points:

**The Problem:**
- "It works on my machine" - Different Node/Python versions cause subtle bugs
- Onboarding friction - New contributors spend hours installing dependencies
- Command sprawl - Scattered scripts, docker commands, and manual steps
- AI pairing issues - Claude Code struggles with inconsistent environments

**The Solution:**

| Tool | What it does | Why it matters |
|------|--------------|----------------|
| **Devbox** | Isolated, reproducible dev environment | Everyone gets identical tools (Node 22, Python 3.12, etc.) without polluting their system. Works on macOS, Linux, and WSL. |
| **go-task** | Task runner with namespaced commands | One way to do things: `task docker:up` instead of memorizing docker-compose flags. Self-documenting via `task --list-all`. |

**Benefits for AI-assisted development:**
- Claude Code can reliably run `task test:e2e` knowing it will work
- Consistent paths via `REPO_ROOT` prevent path-related errors
- Namespaced tasks are discoverable and predictable

**No Devbox? No problem:**
```bash
# Manual alternative (you manage your own tool versions)
docker compose up -d
curl http://localhost:9400/health
```

### Dev Workflow

```bash
devbox shell              # Enter dev environment
task dev:up               # Start with hot reload
task docker:logs          # Watch for changes
```

**What dev mode provides:**
- Python hot reload (uvicorn `--reload`)
- Source code mounted - edit `apps/api/src/` and changes apply immediately
- Node dist folders mounted - rebuild locally, changes reflect without Docker rebuild

**TypeScript changes:**
```bash
task build:mcp            # Rebuild MCP servers
# Or use watch mode:
task dev:watch            # Auto-rebuild on file changes
```

**Note:** Dev and prod use the same ports (9400). Stop one before starting the other.

## Claude Code Integration

This repo includes built-in slash commands for Claude Code users. When you open this project in Claude Code, you get instant access to testing and troubleshooting tools.

### Available Commands

| Command | Description |
|---------|-------------|
| `/test` | End-to-end test of gateway health, tools, and pre-warming |
| `/test persistence` | Full test including data persistence across restart |
| `/status` | Quick status check of containers, API, and servers |
| `/troubleshoot [issue]` | Diagnose issues (startup, timeout, tools, connection) |

### Usage

```bash
# In Claude Code TUI, just type:
/test                    # Run full test suite
/status                  # Quick health check
/troubleshoot timeout    # Debug timeout issues
```

### How It Works

Commands live in `.claude/commands/` and become prompts that Claude executes with appropriate tool permissions. This means:

- **Zero setup** - Commands are available as soon as you open the repo
- **Context-aware** - Commands reference project files and config automatically
- **Safe** - Tool permissions are scoped (only docker, curl, MCP tools)

### Creating Custom Commands

Add a markdown file to `.claude/commands/`:

```markdown
# .claude/commands/my-command.md
---
description: What this command does
allowed-tools: Bash(docker*), mcp__airis-mcp-gateway__*
---

Your prompt here. Use $ARGUMENTS for user input.
```

## Verify Installation

```bash
# Check health
curl http://localhost:9400/health

# List all tools
curl http://localhost:9400/api/tools/combined | jq '.tools_count'

# Check server status
curl http://localhost:9400/api/tools/status | jq '.servers[] | {name, status}'
```

## Adding New Servers

### Python MCP Server (uvx)

```json
{
  "my-server": {
    "command": "uvx",
    "args": ["my-mcp-server"],
    "enabled": true,
    "mode": "cold"
  }
}
```

### Node.js MCP Server (npx)

```json
{
  "my-server": {
    "command": "npx",
    "args": ["-y", "@org/my-mcp-server"],
    "enabled": true,
    "mode": "cold"
  }
}
```

## Related Projects

| Project | Description |
|---------|-------------|
| [airis-agent](https://github.com/agiletec-inc/airis-agent) | Intelligence layer - confidence checks, deep research |
| [mindbase](https://github.com/agiletec-inc/mindbase) | Cross-session semantic memory |
| [airis-workspace](https://github.com/agiletec-inc/airis-workspace) | Docker-first monorepo manager |

## Documentation

### MCP Server Usage Notes

Detailed usage guides and common issues for individual MCP servers:

**快速导航**:
- [MCP Usage Notes Index](docs/mcp-usage-notes/README.md) - 完整的 MCP 服务器索引 (13/13 覆盖率, 多维导航)
- [Quick Index](docs/mcp-usage-notes/QUICK_INDEX.md) - 按工具名称/功能/问题快速查询 (112 个工具)
- [Documentation Template](docs/mcp-usage-notes/TEMPLATE.md) - 标准文档模板 (10 个章节)
- [Maintenance Checklist](docs/mcp-usage-notes/MAINTENANCE_CHECKLIST.md) - 维护和质量检查清单

**核心服务器文档**:
- [Serena MCP](docs/mcp-usage-notes/SERENA_MCP_USAGE_NOTES.md) - 语义代码理解和项目内存 (23 工具)
- [Tavily MCP](docs/mcp-usage-notes/TAVILY_MCP_USAGE_NOTES.md) - Web 搜索和实时信息 (4 工具, API key 设置)
- [Context7 MCP](docs/mcp-usage-notes/CONTEXT7_MCP_USAGE_NOTES.md) - 官方库文档查询 (2 工具, 两步流程)
- [Memory MCP](docs/mcp-usage-notes/MEMORY_MCP_USAGE_NOTES.md) - 知识图谱管理 (9 工具, 实体/关系/观察)
- [Playwright MCP](docs/mcp-usage-notes/PLAYWRIGHT_MCP_USAGE_NOTES.md) - 浏览器自动化 (22 工具)

查看 [完整列表](docs/mcp-usage-notes/README.md#完整服务器列表) 了解所有 13 个服务器的详细文档。

### Architecture & Design

- [Architecture Overview](ARCHITECTURE.md) - System design and component interaction
- [Intent Routing](docs/intent-routing.md) - Dynamic MCP routing details
- [Migration Guide](docs/MIGRATION.md) - Upgrading from previous versions

## Troubleshooting

### Check Status

```bash
docker compose ps
docker compose logs --tail 50 api
curl http://localhost:9400/metrics
```

### Reset

```bash
docker compose down -v
docker compose up -d
```

### Process Server Issues

```bash
# Check specific server status
curl http://localhost:9400/process/servers/memory | jq

# View server logs
docker compose logs api | grep -i memory
```

### MCP Tool Parameter Errors

If you encounter parameter validation errors like:

```
Error: Field required [type=missing, input_value={'filename': ...
```

**Solution**: Use `airis-schema` to check correct parameter names:

```bash
# Step 1: Find the tool
airis-find query="memory"

# Step 2: Check parameter schema
airis-schema tool="serena:write_memory"

# Step 3: Use correct parameters
airis-exec tool="serena:write_memory" arguments={"memory_file_name": "...", "content": "..."}
```

See [MCP Usage Notes](docs/mcp-usage-notes/) for detailed examples.

## License

MIT
