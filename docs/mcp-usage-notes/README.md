# MCP 使用注意事项索引

**目的**: 集中记录各个 MCP 服务器的常见问题、参数陷阱和最佳实践

---

## 文档结构

```
docs/mcp-usage-notes/
├── README.md (本文件)
├── SERENA_MCP_USAGE_NOTES.md
├── TAVILY_MCP_USAGE_NOTES.md
├── CONTEXT7_MCP_USAGE_NOTES.md
├── PLAYWRIGHT_MCP_USAGE_NOTES.md
├── MAGIC_MCP_USAGE_NOTES.md
├── MORPHLLM_MCP_USAGE_NOTES.md
├── CHROME_DEVTOOLS_MCP_USAGE_NOTES.md
├── AIRIS_AGENT_MCP_USAGE_NOTES.md
├── AIRIS_COMMANDS_MCP_USAGE_NOTES.md
├── AIRIS_GATEWAY_CONTROL_MCP_USAGE_NOTES.md
├── MEMORY_MCP_USAGE_NOTES.md
├── FETCH_MCP_USAGE_NOTES.md
└── SEQUENTIAL_THINKING_MCP_USAGE_NOTES.md
```

---

## 已记录的 MCP 服务器

### [Serena MCP](SERENA_MCP_USAGE_NOTES.md)

**功能**: 语义代码理解和项目内存管理

**常见问题**:
- ❌ 参数名称错误: `filename` → ✅ `memory_file_name`
- ❌ 忘记查询工具签名 → ✅ 使用 `airis-schema` 查询

**最后更新**: 2025-12-29

### [Tavily MCP](TAVILY_MCP_USAGE_NOTES.md)

**功能**: Web 搜索和实时信息检索

**常见问题**:
- ❌ API Key 未设置 → ✅ 在 `~/.zshrc` 中设置 `TAVILY_API_KEY`
- ❌ API Key 无效 → ✅ 重新获取并验证格式（应以 `tvly-` 开头）

**最后更新**: 2025-12-29

### [Context7 MCP](CONTEXT7_MCP_USAGE_NOTES.md)

**功能**: 官方库文档查询

**常见问题**:
- ❌ 直接使用库名称 → ✅ 先调用 `resolve-library-id` 获取 Library ID
- ❌ 查询结果为空 → ✅ 使用更具体的查询关键词

**最后更新**: 2025-12-29

### [Playwright MCP](PLAYWRIGHT_MCP_USAGE_NOTES.md)

**功能**: 浏览器自动化和网页交互

**常见问题**:
- ❌ 浏览器未安装 → ✅ 使用 `browser_install` 工具安装 Chromium
- ❌ 元素引用过期 → ✅ 使用 `browser_snapshot` 获取最新的 ref
- ❌ 混淆截图和快照 → ✅ 操作用 `browser_snapshot`，可视化用 `browser_take_screenshot`

**最后更新**: 2025-12-29

### [Magic MCP](MAGIC_MCP_USAGE_NOTES.md)

**功能**: UI 组件生成和 Logo 搜索

**常见问题**:
- ❌ 使用相对路径 → ✅ 必须使用绝对路径（`absolutePathToCurrentFile`）
- ❌ 搜索查询太宽泛 → ✅ 使用具体的组件类型（"modal dialog" 而非 "component"）
- ❌ Logo 名称错误 → ✅ 使用小写官方品牌名称（"github" 而非 "GitHub Inc."）

**最后更新**: 2025-12-29

### [MorphLLM MCP](MORPHLLM_MCP_USAGE_NOTES.md)

**功能**: 高速文件编辑和智能代码库搜索

**常见问题**:
- ❌ 不使用占位符 → ✅ 使用 `// ... existing code ...` 表示未更改代码
- ❌ 在 Cursor 中直接编辑 → ✅ 先添加空行使文件可编辑
- ❌ 编辑大文件 (>2000 行) → ✅ 使用传统搜索替换工具
- ❌ 使用相对路径搜索 → ✅ `repo_path` 必须是绝对路径

**最后更新**: 2025-12-29

### [Chrome DevTools MCP](CHROME_DEVTOOLS_MCP_USAGE_NOTES.md)

**功能**: Chrome 浏览器调试和性能分析

**常见问题**:
- ❌ Chrome 未运行 → ✅ 使用 `--remote-debugging-port=9222` 启动 Chrome
- ❌ 端口冲突 → ✅ 检查 9222 端口是否被占用
- ❌ 性能分析数据过大 → ✅ 使用 `duration` 参数限制采样时间

**最后更新**: 2025-12-29

### [AIRIS Agent MCP](AIRIS_AGENT_MCP_USAGE_NOTES.md)

**功能**: 智能编排和自动化（项目索引、深度研究、代码生成、MCP管理）

**常见问题**:
- ❌ API 连接失败 → ✅ 确保 AIRIS MCP Gateway 在 9400 端口运行
- ❌ 工作区路径错误 → ✅ 使用绝对路径或确保在正确目录运行
- ❌ MCP 服务器操作失败 → ✅ 检查 `mcp-config.json` 配置正确性

**最后更新**: 2025-12-29

### [AIRIS Commands MCP](AIRIS_COMMANDS_MCP_USAGE_NOTES.md)

**功能**: 配置管理和 Profile 操作

**常见问题**:
- ❌ 配置文件路径错误 → ✅ 确保 `mcp-config.json` 在正确位置
- ❌ JSON 格式错误 → ✅ 使用 `jq` 验证 JSON 格式
- ❌ Profile 覆盖失败 → ✅ 检查文件权限和备份是否存在

**最后更新**: 2025-12-29

### [AIRIS Gateway Control MCP](AIRIS_GATEWAY_CONTROL_MCP_USAGE_NOTES.md)

**功能**: 网关状态监控和服务器管理

**常见问题**:
- ❌ 状态查询失败 → ✅ 确保 Gateway 正在运行
- ❌ 服务器无法启用/禁用 → ✅ 检查 `mcp-config.json` 配置
- ❌ 工具数量为 0 → ✅ 这是内部管理服务器，无独立工具

**最后更新**: 2025-12-29

### [Memory MCP](MEMORY_MCP_USAGE_NOTES.md)

**功能**: 知识图谱管理 (实体、关系、观察)

**常见问题**:
- ❌ 实体名称冲突 → ✅ 先使用 `search_nodes` 检查是否存在
- ❌ 关系类型模糊 → ✅ 使用主动语态 ("uses", "manages" 而非 "related_to")
- ❌ 观察数组为空 → ✅ 必须提供至少一个观察

**最后更新**: 2025-12-29

### [Fetch MCP](FETCH_MCP_USAGE_NOTES.md)

**功能**: 网页抓取和 Markdown 转换

**常见问题**:
- ❌ URL 格式错误 → ✅ 必须包含 `http://` 或 `https://` 协议
- ❌ 内容被截断 → ✅ 增加 `max_length` 或使用 `start_index` 分页
- ❌ Markdown 转换不完整 → ✅ 使用 `raw: true` 获取原始 HTML

**最后更新**: 2025-12-29

### [Sequential-thinking MCP](SEQUENTIAL_THINKING_MCP_USAGE_NOTES.md)

**功能**: 结构化思维链推理 (支持修正和分支)

**常见问题**:
- ❌ 思考步数估计不准 → ✅ 动态调整 `totalThoughts`,这只是估计值
- ❌ 过早结束思考链 → ✅ 持续设置 `nextThoughtNeeded: true` 直到真正完成
- ❌ 修正时未指定步骤 → ✅ 设置 `isRevision: true` 时必须指定 `revisesThought`

**最后更新**: 2025-12-29

---

## 通用调试流程

所有 MCP 工具的使用都遵循以下三步流程：

```
1. airis-find(query: "keyword")       # 搜索相关工具
2. airis-schema(tool: "server:name")  # 查看参数签名
3. airis-exec(tool: "...", args: {})  # 执行工具
```

---

## 添加新的使用注意事项

当发现新的 MCP 工具使用问题时：

1. **创建新文档**:
   ```bash
   touch docs/mcp-usage-notes/{SERVER_NAME}_MCP_USAGE_NOTES.md
   ```

2. **使用统一模板**:
   - 概述（服务器功能）
   - 常见错误和修复
   - 工具参考（参数签名）
   - 最佳实践
   - FAQ

3. **更新本索引**:
   - 在"已记录的 MCP 服务器"部分添加链接
   - 注明最后更新日期

---

## 相关资源

- **AIRIS MCP Gateway 主文档**: [README.md](../../README.md)
- **全局快速参考**: `~/.claude/mcp-notes/QUICK_REFERENCE.md`
- **架构设计**: [ARCHITECTURE.md](../../ARCHITECTURE.md)

---

## 维护指南

**更新频率**: 每次遇到新的 MCP 工具问题时立即更新

**版本控制**: 每个文档都应包含版本历史表

**反馈机制**: 如发现文档错误或遗漏，直接修改并提交 PR

---

**最后更新**: 2025-12-29
**维护者**: 自动从使用经验中提炼
