# MCP 使用注意事项索引

**目的**: 集中记录各个 MCP 服务器的常见问题、参数陷阱和最佳实践

**文档覆盖率**: ✅ 13/13 (100%) - 所有已启用的 MCP 服务器都有完整文档

---

## 📑 目录

- [快速导航](#快速导航)
- [按使用场景分类](#按使用场景分类)
- [按工具数量排序](#按工具数量排序)
- [完整服务器列表](#完整服务器列表)
- [常见错误速查表](#常见错误速查表)
- [通用调试流程](#通用调试流程)
- [文档维护指南](#文档维护指南)

---

## 🚀 快速导航

### 按使用场景查找

| 场景 | 推荐 MCP 服务器 | 核心工具 |
|------|----------------|---------|
| **代码理解和搜索** | [Serena](#serena-mcp), [MorphLLM](#morphllm-mcp) | semantic_search, repo_query |
| **浏览器自动化** | [Playwright](#playwright-mcp), [Chrome DevTools](#chrome-devtools-mcp) | browser_navigate, console_logs |
| **Web 搜索和抓取** | [Tavily](#tavily-mcp), [Fetch](#fetch-mcp) | search, fetch |
| **知识管理** | [Memory](#memory-mcp), [Serena](#serena-mcp) | create_entities, write_memory |
| **文档查询** | [Context7](#context7-mcp) | resolve_library_id, query_docs |
| **UI 组件生成** | [Magic](#magic-mcp) | generate_ui, search_logos |
| **代码编辑** | [MorphLLM](#morphllm-mcp) | morph_file, repo_query |
| **结构化推理** | [Sequential-thinking](#sequential-thinking-mcp) | sequential_thinking |
| **项目管理** | [AIRIS Agent](#airis-agent-mcp), [AIRIS Commands](#airis-commands-mcp) | index_repo, get_config |
| **网关管理** | [AIRIS Gateway Control](#airis-gateway-control-mcp) | gateway_status, enable_server |

### 按模式分类

| 模式 | MCP 服务器 | 说明 |
|------|-----------|------|
| **HOT** (常驻内存) | airis-agent, memory, gateway-control, airis-commands | 立即响应，无启动延迟 |
| **COLD** (按需启动) | 其余 9 个服务器 | 首次使用时启动，空闲后自动终止 |

---

## 📊 按工具数量排序

| 排名 | MCP 服务器 | 工具数 | 文档大小 | 模式 |
|------|-----------|--------|---------|------|
| 1 | [Serena](#serena-mcp) | 23 | 6.1K | COLD |
| 2 | [Playwright](#playwright-mcp) | 22 | 16K | COLD |
| 3 | [Chrome DevTools](#chrome-devtools-mcp) | 17 | 22K | COLD |
| 4 | [AIRIS Agent](#airis-agent-mcp) | 15 | 26K | HOT |
| 5 | [Memory](#memory-mcp) | 9 | 13K | HOT |
| 6 | [AIRIS Commands](#airis-commands-mcp) | 8 | 18K | HOT |
| 7 | [Tavily](#tavily-mcp) | 4 | 15K | COLD |
| 8 | [MorphLLM](#morphllm-mcp) | 4 | 16K | COLD |
| 9 | [AIRIS Gateway Control](#airis-gateway-control-mcp) | 3 | 4.6K | HOT |
| 10 | [Magic](#magic-mcp) | 3 | 15K | COLD |
| 11 | [Context7](#context7-mcp) | 2 | 8.0K | COLD |
| 12 | [Fetch](#fetch-mcp) | 1 | 11K | COLD |
| 13 | [Sequential-thinking](#sequential-thinking-mcp) | 1 | 14K | COLD |

**总计**: 112 个工具 across 13 MCP 服务器

---

## 📚 完整服务器列表

### Serena MCP

📄 [完整文档](SERENA_MCP_USAGE_NOTES.md)

**功能**: 语义代码理解和项目内存管理

**工具数**: 23 个 | **模式**: COLD | **文档**: 6.1K

**常见问题**:
- ❌ 参数名称错误: `filename` → ✅ `memory_file_name`
- ❌ 忘记查询工具签名 → ✅ 使用 `airis-schema` 查询

**核心工具**: `write_memory`, `read_memory`, `semantic_search`

**最后更新**: 2025-12-29

---

### Tavily MCP

📄 [完整文档](TAVILY_MCP_USAGE_NOTES.md)

**功能**: Web 搜索和实时信息检索

**工具数**: 4 个 | **模式**: COLD | **文档**: 15K

**常见问题**:
- ❌ API Key 未设置 → ✅ 在 `.env` 或 `~/.zshrc` 中设置 `TAVILY_API_KEY`
- ❌ API Key 无效 → ✅ 重新获取并验证格式（应以 `tvly-` 开头）

**核心工具**: `search`, `extract`, `crawl`, `map`

**API Key 设置**:
```bash
# .env
TAVILY_API_KEY=tvly-xxxxxxxxxxxxxx

# 或 ~/.zshrc
export TAVILY_API_KEY=tvly-xxxxxxxxxxxxxx
```

**最后更新**: 2025-12-29

---

### Context7 MCP

📄 [完整文档](CONTEXT7_MCP_USAGE_NOTES.md)

**功能**: 官方库文档查询（React, Vue, TypeScript 等）

**工具数**: 2 个 | **模式**: COLD | **文档**: 8.0K

**常见问题**:
- ❌ 直接使用库名称 → ✅ 先调用 `resolve-library-id` 获取 Library ID
- ❌ 查询结果为空 → ✅ 使用更具体的查询关键词

**核心工具**: `resolve-library-id`, `query-docs`

**典型流程**:
```
Step 1: resolve-library-id(library_name: "react")
Step 2: query-docs(library_id: "xxx", query: "useState hook")
```

**最后更新**: 2025-12-29

---

### Playwright MCP

📄 [完整文档](PLAYWRIGHT_MCP_USAGE_NOTES.md)

**功能**: 浏览器自动化和网页交互

**工具数**: 22 个 | **模式**: COLD | **文档**: 16K

**常见问题**:
- ❌ 浏览器未安装 → ✅ 使用 `browser_install` 工具安装 Chromium
- ❌ 元素引用过期 → ✅ 使用 `browser_snapshot` 获取最新的 ref
- ❌ 混淆截图和快照 → ✅ 操作用 `browser_snapshot`，可视化用 `browser_take_screenshot`

**核心工具**: `browser_navigate`, `browser_snapshot`, `browser_click`, `browser_fill`

**最后更新**: 2025-12-29

---

### Magic MCP

📄 [完整文档](MAGIC_MCP_USAGE_NOTES.md)

**功能**: UI 组件生成和 Logo 搜索

**工具数**: 3 个 | **模式**: COLD | **文档**: 15K

**常见问题**:
- ❌ 使用相对路径 → ✅ 必须使用绝对路径（`absolutePathToCurrentFile`）
- ❌ 搜索查询太宽泛 → ✅ 使用具体的组件类型（"modal dialog" 而非 "component"）
- ❌ Logo 名称错误 → ✅ 使用小写官方品牌名称（"github" 而非 "GitHub Inc."）

**核心工具**: `generate_ui`, `search_ui`, `search_logos`

**最后更新**: 2025-12-29

---

### MorphLLM MCP

📄 [完整文档](MORPHLLM_MCP_USAGE_NOTES.md)

**功能**: 高速文件编辑和智能代码库搜索

**工具数**: 4 个 | **模式**: COLD | **文档**: 16K

**常见问题**:
- ❌ 不使用占位符 → ✅ 使用 `// ... existing code ...` 表示未更改代码
- ❌ 在 Cursor 中直接编辑 → ✅ 先添加空行使文件可编辑
- ❌ 编辑大文件 (>2000 行) → ✅ 使用传统搜索替换工具
- ❌ 使用相对路径搜索 → ✅ `repo_path` 必须是绝对路径

**核心工具**: `morph_file`, `repo_query`, `grep_search`, `semantic_query`

**最后更新**: 2025-12-29

---

### Chrome DevTools MCP

📄 [完整文档](CHROME_DEVTOOLS_MCP_USAGE_NOTES.md)

**功能**: Chrome 浏览器调试和性能分析

**工具数**: 17 个 | **模式**: COLD | **文档**: 22K

**常见问题**:
- ❌ Chrome 未运行 → ✅ 使用 `--remote-debugging-port=9222` 启动 Chrome
- ❌ 端口冲突 → ✅ 检查 9222 端口是否被占用
- ❌ 性能分析数据过大 → ✅ 使用 `duration` 参数限制采样时间

**核心工具**: `console_logs`, `network_logs`, `performance_profile`

**Chrome 启动命令**:
```bash
# macOS
/Applications/Google\ Chrome.app/Contents/MacOS/Google\ Chrome --remote-debugging-port=9222

# Linux
google-chrome --remote-debugging-port=9222
```

**最后更新**: 2025-12-29

---

### AIRIS Agent MCP

📄 [完整文档](AIRIS_AGENT_MCP_USAGE_NOTES.md)

**功能**: 智能编排和自动化（项目索引、深度研究、代码生成、MCP管理）

**工具数**: 15 个 | **模式**: HOT | **文档**: 26K

**常见问题**:
- ❌ API 连接失败 → ✅ 确保 AIRIS MCP Gateway 在 9400 端口运行
- ❌ 工作区路径错误 → ✅ 使用绝对路径或确保在正确目录运行
- ❌ MCP 服务器操作失败 → ✅ 检查 `mcp-config.json` 配置正确性

**核心工具**: `index_repo`, `deep_research`, `generate_code`, `confidence_check`

**最后更新**: 2025-12-29

---

### AIRIS Commands MCP

📄 [完整文档](AIRIS_COMMANDS_MCP_USAGE_NOTES.md)

**功能**: 配置管理和 Profile 操作

**工具数**: 8 个 | **模式**: HOT | **文档**: 18K

**常见问题**:
- ❌ 配置文件路径错误 → ✅ 确保 `mcp-config.json` 在正确位置
- ❌ JSON 格式错误 → ✅ 使用 `jq` 验证 JSON 格式
- ❌ Profile 覆盖失败 → ✅ 检查文件权限和备份是否存在

**核心工具**: `get_config`, `update_config`, `list_profiles`, `apply_profile`

**最后更新**: 2025-12-29

---

### AIRIS Gateway Control MCP

📄 [完整文档](AIRIS_GATEWAY_CONTROL_MCP_USAGE_NOTES.md)

**功能**: 网关状态监控和服务器管理

**工具数**: 3 个 | **模式**: HOT | **文档**: 4.6K

**常见问题**:
- ❌ 状态查询失败 → ✅ 确保 Gateway 正在运行
- ❌ 服务器无法启用/禁用 → ✅ 检查 `mcp-config.json` 配置
- ❌ 工具数量为 0 → ✅ 这是内部管理服务器，无独立工具

**核心工具**: `gateway_status`, `enable_server`, `disable_server`

**最后更新**: 2025-12-29

---

### Memory MCP

📄 [完整文档](MEMORY_MCP_USAGE_NOTES.md)

**功能**: 知识图谱管理 (实体、关系、观察)

**工具数**: 9 个 | **模式**: HOT | **文档**: 13K

**常见问题**:
- ❌ 实体名称冲突 → ✅ 先使用 `search_nodes` 检查是否存在
- ❌ 关系类型模糊 → ✅ 使用主动语态 ("uses", "manages" 而非 "related_to")
- ❌ 观察数组为空 → ✅ 必须提供至少一个观察

**核心工具**: `create_entities`, `create_relations`, `add_observations`, `search_nodes`

**知识图谱结构**:
```
实体 (Entity) ← 关系 (Relation) → 实体 (Entity)
    ↓
观察 (Observation) - 时间戳和具体事实
```

**最后更新**: 2025-12-29

---

### Fetch MCP

📄 [完整文档](FETCH_MCP_USAGE_NOTES.md)

**功能**: 网页抓取和 Markdown 转换

**工具数**: 1 个 | **模式**: COLD | **文档**: 11K

**常见问题**:
- ❌ URL 格式错误 → ✅ 必须包含 `http://` 或 `https://` 协议
- ❌ 内容被截断 → ✅ 增加 `max_length` 或使用 `start_index` 分页
- ❌ Markdown 转换不完整 → ✅ 使用 `raw: true` 获取原始 HTML

**核心工具**: `fetch`

**分页抓取示例**:
```
Step 1: fetch(url, max_length=5000, start_index=0)
Step 2: fetch(url, max_length=5000, start_index=5000)
Step 3: fetch(url, max_length=5000, start_index=10000)
```

**最后更新**: 2025-12-29

---

### Sequential-thinking MCP

📄 [完整文档](SEQUENTIAL_THINKING_MCP_USAGE_NOTES.md)

**功能**: 结构化思维链推理 (支持修正和分支)

**工具数**: 1 个 | **模式**: COLD | **文档**: 14K

**常见问题**:
- ❌ 思考步数估计不准 → ✅ 动态调整 `totalThoughts`,这只是估计值
- ❌ 过早结束思考链 → ✅ 持续设置 `nextThoughtNeeded: true` 直到真正完成
- ❌ 修正时未指定步骤 → ✅ 设置 `isRevision: true` 时必须指定 `revisesThought`

**核心工具**: `sequential_thinking`

**思维链模式**:
```
思考 1 → 思考 2 → 思考 3 → ...
              ↓ (发现错误)
         修正思考 2' → 新思考 3' → ...
```

**最后更新**: 2025-12-29

---

## ⚠️ 常见错误速查表

### 参数错误

| 错误类型 | 常见示例 | 解决方案 | 相关服务器 |
|---------|---------|---------|-----------|
| **参数名称错误** | `filename` 而非 `memory_file_name` | 使用 `airis-schema` 查询正确名称 | Serena, Magic |
| **路径类型错误** | 使用相对路径而非绝对路径 | 转换为绝对路径 | Magic, MorphLLM |
| **缺少必需参数** | 未提供 `observations` 数组 | 检查 schema 的 `required` 字段 | Memory |
| **参数格式错误** | Library 名称而非 Library ID | 先调用 resolve/search 工具 | Context7 |

### 环境配置错误

| 错误类型 | 常见示例 | 解决方案 | 相关服务器 |
|---------|---------|---------|-----------|
| **API Key 未设置** | `TAVILY_API_KEY` 未配置 | 在 `.env` 或环境变量中设置 | Tavily |
| **服务未启动** | Chrome 调试端口未开启 | 使用 `--remote-debugging-port=9222` | Chrome DevTools |
| **浏览器未安装** | Playwright 浏览器缺失 | 运行 `browser_install` | Playwright |
| **Gateway 未运行** | API 连接失败 | 确保 `docker compose up -d` | AIRIS Agent |

### 使用模式错误

| 错误类型 | 常见示例 | 解决方案 | 相关服务器 |
|---------|---------|---------|-----------|
| **混淆工具用途** | 用 screenshot 做操作 | 操作用 snapshot，展示用 screenshot | Playwright |
| **不使用占位符** | 完整重写文件内容 | 使用 `// ... existing code ...` | MorphLLM |
| **查询太宽泛** | 搜索 "component" | 使用具体类型 "modal dialog" | Magic, Context7 |
| **文件过大** | 编辑 >2000 行文件 | 使用传统搜索替换 | MorphLLM |

---

## 🔧 通用调试流程

所有 MCP 工具的使用都遵循以下三步流程：

### Step 1: 发现工具
```typescript
airis-find(query: "keyword")  // 搜索相关工具
```

**示例**:
```typescript
airis-find(query: "memory")
// 返回: memory:create_entities, memory:search_nodes, ...
```

### Step 2: 查看参数
```typescript
airis-schema(tool: "server:tool_name")  // 查看完整参数签名
```

**示例**:
```typescript
airis-schema(tool: "memory:create_entities")
// 返回: { "entities": [...], "relations": [...] }
```

### Step 3: 执行工具
```typescript
airis-exec(tool: "server:tool_name", arguments: {...})
```

**示例**:
```typescript
airis-exec(
  tool: "memory:create_entities",
  arguments: {
    entities: [
      { name: "AIRIS Gateway", entityType: "Product", observations: ["MCP multiplexer"] }
    ]
  }
)
```

### 常见调试技巧

1. **参数错误时**: 复制 `airis-schema` 的输出结构
2. **工具找不到时**: 检查服务器是否启用 (`mcp-config.json`)
3. **执行超时时**: 检查服务器是否处于 COLD 模式（首次启动需要时间）
4. **结果为空时**: 使用更具体的查询关键词

---

## 📝 文档维护指南

### 添加新的使用注意事项

当发现新的 MCP 工具使用问题时：

**1. 创建新文档**:
```bash
touch docs/mcp-usage-notes/{SERVER_NAME}_MCP_USAGE_NOTES.md
```

**2. 使用统一模板**:
- ✅ 元数据（版本、范围、更新时间）
- ✅ 概述（功能、模式、工具数）
- ✅ 常见错误和修复
- ✅ 工具参考（参数签名）
- ✅ 使用示例
- ✅ 最佳实践
- ✅ FAQ
- ✅ 调试技巧
- ✅ 版本历史

**3. 更新本索引**:
- 在"完整服务器列表"部分添加条目
- 更新"按工具数量排序"表格
- 在"按使用场景查找"中添加场景映射
- 注明最后更新日期

### 文档质量标准

✅ **必须包含**:
- 所有工具都通过 `airis-find` 发现
- 所有参数都通过 `airis-schema` 验证
- 核心工具都通过 `airis-exec` 实际测试
- 包含真实错误示例和修复方法

✅ **推荐包含**:
- 使用场景分类
- 常见错误模式
- 最佳实践建议
- 性能优化提示

### 更新频率

- **立即更新**: 发现新的 MCP 工具问题时
- **定期审查**: 每月检查一次文档准确性
- **版本同步**: MCP 服务器升级后验证文档

### 反馈机制

如发现文档错误或遗漏：
1. 直接修改对应的 `*_MCP_USAGE_NOTES.md` 文件
2. 更新本索引文件 (`README.md`)
3. 提交 PR 或 commit，注明改动内容

---

## 📚 相关资源

- **AIRIS MCP Gateway 主文档**: [README.md](../../README.md)
- **架构设计**: [ARCHITECTURE.md](../../ARCHITECTURE.md)
- **配置文件**: [mcp-config.json](../../mcp-config.json)
- **全局快速参考**: `~/.claude/mcp-notes/QUICK_REFERENCE.md`

---

## 📈 文档统计

- **文档覆盖率**: 13/13 (100%)
- **总文档量**: ~198K
- **总工具数**: 112 个
- **HOT 模式服务器**: 4 个
- **COLD 模式服务器**: 9 个
- **平均文档大小**: ~15K
- **最大文档**: AIRIS Agent (26K)
- **最小文档**: AIRIS Gateway Control (4.6K)

---

**最后更新**: 2025-12-29
**维护者**: 自动从使用经验中提炼
**版本**: 2.0 (系统级优化)

---

## 🔖 文档版本历史

| 版本 | 日期 | 变更说明 |
|------|------|---------|
| 2.0 | 2025-12-29 | 系统级优化：添加快速导航、场景分类、错误速查表、统计数据 |
| 1.1 | 2025-12-29 | 添加 Memory, Fetch, Sequential-thinking 文档 (13/13 覆盖率) |
| 1.0 | 2025-12-29 | 初始版本，覆盖 10 个核心 MCP 服务器 |
