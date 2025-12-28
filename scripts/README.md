# 验证方案文件说明

本目录包含 airis-mcp-gateway 工具验证的完整方案。

## 📁 文件结构

```
airis-mcp-gateway/
├── scripts/
│   ├── quick-verify.sh          # Bash 快速验证脚本
│   └── verify-tools.py          # Python 完整验证脚本
├── docs/
│   └── VERIFICATION_GUIDE.md    # 完整验证指南
└── QUICK_VERIFICATION.md        # 快速开始指南
```

## 📄 文件说明

### 1. `QUICK_VERIFICATION.md` ⭐ 推荐首选

**用途**: 快速开始指南

**适合人群**: 所有用户

**内容**:
- 三步验证流程（10秒 + 30秒 + 1分钟）
- 验证结论判断标准
- 常见问题快速排查

**使用**:
```bash
# 阅读快速指南
cat QUICK_VERIFICATION.md

# 或在 GitHub 上查看（格式化更好）
https://github.com/your-repo/airis-mcp-gateway/blob/main/QUICK_VERIFICATION.md
```

---

### 2. `scripts/quick-verify.sh`

**用途**: Bash 快速验证脚本

**适合人群**: 需要自动化检查的用户

**功能**:
- ✅ 健康检查
- ✅ 服务器统计
- ✅ 工具列表
- ✅ Schema 验证
- ✅ 服务器详情

**使用**:
```bash
bash scripts/quick-verify.sh
```

**输出**:
```
========================================
  airis-mcp-gateway 快速验证
========================================

[INFO] 检查 Gateway 健康状态...
[SUCCESS] Gateway 可访问

服务器统计:
  • HOT 模式服务器: 2
  • COLD 模式服务器: 11
  • 总计: 13

工具统计:
  • 可用工具数: 15

... (详细信息)

========================================
验证完成
========================================
```

**依赖**:
- `curl` (必需)
- `jq` (推荐，用于 JSON 格式化)

---

### 3. `scripts/verify-tools.py`

**用途**: Python 完整验证脚本

**适合人群**: 需要详细报告的用户、CI/CD 集成

**功能**:
- ✅ 完整的工具发现
- ✅ 逐一 Schema 验证
- ✅ 详细的测试结果
- ✅ JSON 报告生成
- ✅ 彩色控制台输出

**使用**:
```bash
# 完整验证
python scripts/verify-tools.py

# 跳过 Docker 服务器
python scripts/verify-tools.py --skip-docker

# 仅测试 HOT 模式
python scripts/verify-tools.py --only-hot
```

**输出**:
- 控制台彩色输出
- JSON 报告文件 (`verification-report-{timestamp}.json`)

**依赖**:
- Python 3.7+
- `httpx` (`pip install httpx`)

---

### 4. `docs/VERIFICATION_GUIDE.md`

**用途**: 完整的验证指南和故障排查手册

**适合人群**: 遇到问题的用户、深度用户

**内容**:
- 📋 前置条件检查
- 🚀 快速验证流程
- 🔍 完整验证流程
- 📊 SSE 工具测试方法
- 📈 验证报告解读
- 🛠️ 详细的故障排查指南

**章节**:
1. 前置条件
2. 快速验证
3. 完整验证
4. SSE 工具测试
5. 验证报告解读
6. 故障排查

---

## 🎯 使用场景推荐

### 场景1: 首次安装后的验证

**推荐方案**:
1. 阅读 `QUICK_VERIFICATION.md`
2. 运行 `bash scripts/quick-verify.sh`
3. 在 Claude Code 中实际测试

**耗时**: 约 2-3 分钟

---

### 场景2: 自动化健康检查

**推荐方案**:
```bash
# 定时任务
*/10 * * * * cd /path/to/airis-mcp-gateway && bash scripts/quick-verify.sh > /tmp/mcp-health.log 2>&1
```

---

### 场景3: CI/CD 集成

**推荐方案**:
```yaml
# GitHub Actions 示例
- name: Verify MCP Gateway
  run: |
    python scripts/verify-tools.py
    # 检查退出码
    if [ $? -ne 0 ]; then
      echo "MCP Gateway verification failed"
      exit 1
    fi
```

---

### 场景4: 故障排查

**推荐方案**:
1. 运行 `python scripts/verify-tools.py` 获取详细报告
2. 查看生成的 JSON 报告
3. 参考 `docs/VERIFICATION_GUIDE.md` 的故障排查章节

---

### 场景5: 文档查询

**推荐方案**:
1. 快速参考: `QUICK_VERIFICATION.md`
2. 详细指南: `docs/VERIFICATION_GUIDE.md`
3. 问题排查: `docs/VERIFICATION_GUIDE.md` § 故障排查

---

## 📊 验证方案对比

| 特性 | quick-verify.sh | verify-tools.py | QUICK_VERIFICATION.md |
|------|----------------|-----------------|----------------------|
| **耗时** | ~30秒 | ~1-2分钟 | 阅读+手动测试 ~3分钟 |
| **依赖** | curl, jq | Python, httpx | 无 |
| **输出格式** | 控制台文本 | 控制台 + JSON | Markdown 文档 |
| **详细程度** | 基础 | 完整 | 引导式 |
| **适用场景** | 日常检查 | 完整验证、CI/CD | 首次使用、学习 |

---

## 🔄 验证流程决策树

```
开始
  ├─ 首次使用? ─ 是 ─> 阅读 QUICK_VERIFICATION.md
  │                  ├─> 运行 quick-verify.sh
  │                  └─> 在 Claude Code 中测试
  │
  ├─ 日常健康检查? ─> bash scripts/quick-verify.sh
  │
  ├─ 遇到问题? ─> python scripts/verify-tools.py
  │               ├─> 查看 JSON 报告
  │               └─> 参考 docs/VERIFICATION_GUIDE.md
  │
  └─ CI/CD 集成? ─> python scripts/verify-tools.py
                    └─> 检查退出码和 JSON 报告
```

---

## ✅ 验证成功的标志

### 快速验证（quick-verify.sh）

```bash
[SUCCESS] Gateway 可访问
[SUCCESS] 所有工具 Schema 有效 (15/15)
```

### 完整验证（verify-tools.py）

```
============================================================
✓ 所有测试通过！
============================================================

[SUCCESS] JSON 报告已保存: verification-report-1703812345.json
```

### Claude Code 实际测试

```
Claude Code 成功列出所有工具（包括 Docker 工具）
成功调用至少 2-3 个工具并返回正确结果
无连接错误或调用失败
```

---

## 🆘 获取帮助

如果验证失败或遇到问题：

1. **查看日志**:
   ```bash
   docker logs airis-mcp-gateway
   docker logs airis-mcp-gateway-core
   ```

2. **参考文档**:
   - [VERIFICATION_GUIDE.md § 故障排查](docs/VERIFICATION_GUIDE.md#故障排查)
   - [README.md § Troubleshooting](README.md#troubleshooting)

3. **提交 Issue**:
   - 附上完整的验证报告 JSON
   - 附上容器日志
   - 描述具体的错误现象

---

**最后更新**: 2025-12-28
**版本**: 1.0.0
