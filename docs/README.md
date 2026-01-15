# airis-mcp-gateway 完整文档

## 文档导航

本目录包含 airis-mcp-gateway 与 SuperClaude 集成的完整文档。请根据您的需要选择相应的指南。

---

## 📚 文档清单

### 🚀 [快速开始](./SETUP_GUIDE.md#快速开始5分钟)
**用时：5 分钟**

如果你想快速启动系统，查看以下部分：
- 前置要求检查清单
- 一键启动命令
- 预期输出验证

---

### 📖 [完整安装和配置指南](./SETUP_GUIDE.md)
**预计时间：30-60 分钟**

**适合人群：** 初次安装或从零开始配置

**主要内容：**
1. **准备环境** - 安装 Docker、Docker Compose、Ollama
2. **配置项目** - 项目目录结构和必要文件
3. **安装 Ollama** - Embedding 模型配置
4. **Docker 网络问题处理** - 常见网络错误解决
5. **启动 Docker Compose** - 完整的启动步骤
6. **验证服务** - 健康检查和功能测试
7. **Claude Code 注册** - MCP 服务器注册
8. **完整检查清单** - 验证所有配置

**关键命令：**
```bash
docker compose up -d
curl http://localhost:9400/health
claude mcp add --scope user --transport sse airis-mcp-gateway http://localhost:9400/sse
```

---

### 🏗️ [系统架构](./ARCHITECTURE.md)
**读者：** 需要理解系统设计和实现原理的开发者

**主要内容：**
1. **整体架构** - 系统组件和数据流（包含 ASCII 图）
2. **关键组件说明：**
   - FastAPI Gateway (9400)
   - Docker MCP Gateway (9390)
   - Mindbase 知识图谱
   - Process Manager (冷启动)
   - PostgreSQL + pgvector
   - Ollama Embedding
3. **数据流** - 查询和存储流程
4. **通信协议** - SSE、HTTP、MCP
5. **配置管理** - ~/.claude.json、mcp-config.json、catalogs
6. **性能特性** - 资源使用、启动时间、Token 优化
7. **扩展性** - 添加新服务器的方法
8. **安全性** - 隔离、认证、数据保护
9. **故障排除架构** - 日志位置和健康检查

**架构核心：**
- 混合 MCP 路由（Docker + Process）
- Dynamic MCP：98% Token 节省
- 冷启动和闲置销毁
- Schema 延迟加载

---

### 🔧 [故障排除指南](./TROUBLESHOOTING.md)
**读者：** 遇到问题需要快速解决的用户

**8 个常见问题和解决方案：**
1. **Docker Compose 启动失败** - 网络代理问题
2. **Gateway 健康检查超时** - 初始化时间过长
3. **Mindbase 无法连接 Ollama** - Embedding 失败
4. **Claude Code 找不到 MCP** - 注册或连接问题
5. **PostgreSQL 连接被拒绝** - 数据库问题
6. **MCP 服务器 Pending 状态** - 启动失败
7. **高内存使用率** - 资源限制
8. **Tool names must be unique** - 重复工具名

**包含内容：**
- 症状识别
- 根本原因分析
- 多种解决方案
- 调试技巧
- 完全重置步骤
- 诊断信息收集

**快速诊断：**
```bash
docker ps  # 检查容器状态
curl http://localhost:9400/health  # 检查 API
docker logs -f airis-mcp-gateway  # 查看日志
```

---

### 🛠️ [维护和扩展指南](./MAINTENANCE.md)
**读者：** 需要维护、更新或扩展系统的运维人员

**主要内容：**
1. **日常维护**
   - 每周/每月检查任务
   - 日志管理
   - 性能监视

2. **重启和更新**
   - 重启特定或全部服务
   - 更新镜像
   - 重建容器

3. **数据备份和恢复**
   - 完整 SQL 备份
   - 增量备份（WAL）
   - Volume 备份
   - 数据恢复步骤

4. **MCP 服务器管理**
   - 启用/禁用服务器
   - 添加新服务器
   - 更新现有服务器

5. **性能优化**
   - 减少内存占用
   - 加快启动速度
   - 资源限制配置

6. **扩展和集成**
   - 自定义 Mindbase 配置
   - 集成外部工具

7. **故障恢复**
   - 重置单个组件
   - 完全重置
   - 自动监视脚本

---

## 🔍 按场景查找指南

### 场景 1：我是新用户，想快速启动系统
**推荐阅读：** [快速开始](./SETUP_GUIDE.md#快速开始5分钟) (5 分钟)

### 场景 2：我是新用户，想完全理解安装过程
**推荐阅读：**
1. [完整安装指南](./SETUP_GUIDE.md) (30-60 分钟)
2. [系统架构](./ARCHITECTURE.md) (理解设计)

### 场景 3：系统遇到问题，需要快速解决
**推荐阅读：** [故障排除指南](./TROUBLESHOOTING.md) → 查找你的症状 → 按解决方案操作

### 场景 4：需要维护、备份或更新系统
**推荐阅读：** [维护和扩展指南](./MAINTENANCE.md)

### 场景 5：想要理解系统如何工作
**推荐阅读：** [系统架构](./ARCHITECTURE.md)

### 场景 6：想要添加新的 MCP 服务器或集成工具
**推荐阅读：**
1. [系统架构](./ARCHITECTURE.md#扩展性)
2. [维护和扩展指南](./MAINTENANCE.md#扩展和集成)

---

## 📊 文档速查表

| 问题 | 查看文档 |
|------|---------|
| 如何快速启动？ | [快速开始](./SETUP_GUIDE.md#快速开始5分钟) |
| Docker 启动失败 | [故障排除 - 问题 1](./TROUBLESHOOTING.md#问题-1-docker-compose-启动失败---网络错误) |
| Gateway 超时 | [故障排除 - 问题 2](./TROUBLESHOOTING.md#问题-2-gateway-容器启动失败---健康检查超时) |
| Ollama 连接失败 | [故障排除 - 问题 3](./TROUBLESHOOTING.md#问题-3-mindbase-无法连接-ollama---embedding-失败) |
| 找不到 MCP | [故障排除 - 问题 4](./TROUBLESHOOTING.md#问题-4-claude-code-找不到-airis-mcp-gateway) |
| 数据库错误 | [故障排除 - 问题 5](./TROUBLESHOOTING.md#问题-5-postgresql-连接被拒绝) |
| 需要备份数据 | [维护 - 数据备份](./MAINTENANCE.md#数据备份和恢复) |
| 添加新 MCP 服务器 | [维护 - 添加新服务器](./MAINTENANCE.md#添加新的-mcp-服务器) |
| 理解架构 | [系统架构](./ARCHITECTURE.md) |

---

## 🎯 关键流程

### 首次安装流程

```
1. 检查前置要求
   ↓
2. 安装 Docker 和 Docker Compose
   ↓
3. 安装 Ollama 和下载模型
   ↓
4. 启动 Docker Compose 栈
   ↓
5. 验证所有服务健康
   ↓
6. 注册到 Claude Code
   ↓
7. 重启 Claude Code
   ↓
✅ 完成！
```

详见：[完整安装指南 - 7 个步骤](./SETUP_GUIDE.md#完整安装步骤)

### 故障排除流程

```
1. 症状识别
   ↓
2. 检查相关日志
   ↓
3. 在故障排除指南中查找症状
   ↓
4. 按照解决方案操作
   ↓
5. 验证问题已解决
   ↓
✅ 完成或升级到更复杂步骤
```

详见：[故障排除指南](./TROUBLESHOOTING.md)

### 日常维护流程

```
每周：
  1. 检查容器健康状态
  2. 查看错误日志

每月：
  1. 备份数据库
  2. 清理 Docker 资源
  3. 检查镜像更新

按需：
  1. 更新镜像
  2. 添加新服务器
  3. 修改配置
```

详见：[维护指南 - 日常维护](./MAINTENANCE.md#日常维护)

---

## 📞 获取帮助

### 问题排查步骤

1. **快速检查：**
   ```bash
   docker ps                              # 容器状态
   curl http://localhost:9400/health     # API 健康
   claude mcp list                        # MCP 注册
   ```

2. **查看日志：**
   ```bash
   docker compose logs -f --tail=50      # 最后 50 行
   docker logs airis-mcp-gateway         # 特定容器
   ```

3. **查找解决方案：** 在 [故障排除指南](./TROUBLESHOOTING.md) 中查找你的症状

4. **收集诊断信息：** 参考 [故障排除 - 获取帮助](./TROUBLESHOOTING.md#获取帮助)

### 文档组织

```
docs/
├── README.md                    ← 你在这里（文档导航）
├── SETUP_GUIDE.md              ← 安装和配置
├── ARCHITECTURE.md             ← 系统设计
├── TROUBLESHOOTING.md          ← 问题解决
└── MAINTENANCE.md              ← 维护和扩展
```

---

## 🌟 重要资源

### 快速命令参考

```bash
# 启动
docker compose up -d

# 查看状态
docker ps
docker compose logs -f

# 测试 API
curl http://localhost:9400/health
curl http://localhost:9400/api/tools/combined | jq '.total'

# 注册到 Claude Code
claude mcp add --scope user --transport sse airis-mcp-gateway http://localhost:9400/sse

# 查看 MCP 列表
claude mcp list

# 备份数据库
docker exec mindbase-postgres-dev pg_dump -U mindbase mindbase > backup.sql

# 停止服务
docker compose down

# 完全重置（删除数据）
docker compose down -v
```

### 关键配置文件

| 文件 | 用途 | 查看位置 |
|------|------|---------|
| `docker-compose.yml` | 容器编排 | 项目根目录 |
| `mcp-config.json` | Process MCP 服务器 | 项目根目录 |
| `catalogs/airis-catalog.yaml` | Docker MCP 服务器 | 项目目录 |
| `~/.claude.json` | Claude Code MCP 注册 | 用户主目录 |
| `apps/api/src/main.py` | API 实现 | 项目目录 |

---

## 💡 最佳实践

1. **定期备份** - 每周备份 Mindbase 数据库
2. **监视日志** - 设置日志监视以早期发现问题
3. **资源限制** - 为 Docker 容器设置内存和 CPU 限制
4. **保持更新** - 定期检查和更新 MCP 服务器
5. **文档记录** - 记录任何自定义配置或添加的服务器

---

## ✅ 检查清单

### 首次安装
- [ ] 已阅读[快速开始](./SETUP_GUIDE.md#快速开始5分钟)
- [ ] 已安装 Docker 和 Docker Compose
- [ ] 已安装 Ollama 并下载了模型
- [ ] Docker Compose 栈已启动
- [ ] 所有容器显示 "healthy"
- [ ] API 健康检查返回成功
- [ ] MCP 服务器已注册到 Claude Code

### 遇到问题
- [ ] 已查阅[故障排除指南](./TROUBLESHOOTING.md)
- [ ] 已收集诊断日志
- [ ] 已按照解决方案操作
- [ ] 已验证问题已解决

---

## 📝 文档版本

- **版本：** 1.0
- **最后更新：** 2025-12-28
- **涵盖的系统版本：** airis-mcp-gateway v1.0+
- **支持的 Claude Code 版本：** 2.0.0+

---

**享受使用 airis-mcp-gateway 和 SuperClaude！** 🚀

