#!/bin/bash
# Mindbase 完整功能前置工作自动化脚本
# 用途：安装和配置 Ollama + Mindbase 集成

set -e

echo "🚀 开始 Mindbase 前置工作配置..."

# Step 1: 检查 Ollama 是否已安装
echo ""
echo "Step 1: 检查 Ollama..."
if command -v ollama &> /dev/null; then
    echo "✅ Ollama 已安装: $(ollama --version)"
else
    echo "❌ Ollama 未安装"
    echo "请运行以下命令安装 Ollama:"
    echo ""
    echo "  # Linux:"
    echo "  curl -fsSL https://ollama.com/install.sh | sh"
    echo ""
    echo "  # macOS:"
    echo "  brew install ollama"
    echo ""
    exit 1
fi

# Step 2: 检查 Ollama 服务
echo ""
echo "Step 2: 检查 Ollama 服务..."
if curl -s http://localhost:11434/api/version &> /dev/null; then
    echo "✅ Ollama 服务运行中"
else
    echo "⚠️  Ollama 服务未运行"
    echo "请运行: ollama serve"
    echo ""
    read -p "是否现在启动 Ollama 服务？(y/n) " -n 1 -r
    echo
    if [[ $REPLY =~ ^[Yy]$ ]]; then
        echo "启动 Ollama 服务..."
        ollama serve &
        sleep 3
    else
        exit 1
    fi
fi

# Step 3: 下载 embedding 模型
echo ""
echo "Step 3: 下载 nomic-embed-text 模型..."
if ollama list | grep -q "nomic-embed-text"; then
    echo "✅ nomic-embed-text 模型已存在"
else
    echo "📥 正在下载 nomic-embed-text 模型（约 274MB）..."
    ollama pull nomic-embed-text
fi

# Step 4: 测试 embedding
echo ""
echo "Step 4: 测试 embedding 功能..."
EMBEDDING_TEST=$(curl -s http://localhost:11434/api/embeddings -d '{
  "model": "nomic-embed-text",
  "prompt": "test embedding"
}')

if echo "$EMBEDDING_TEST" | grep -q "embedding"; then
    echo "✅ Embedding 功能正常"
else
    echo "❌ Embedding 测试失败"
    echo "响应: $EMBEDDING_TEST"
    exit 1
fi

# Step 5: 验证 Gateway 状态
echo ""
echo "Step 5: 验证 Gateway 和 Mindbase..."
if curl -s http://localhost:9400/health | grep -q "healthy"; then
    echo "✅ Gateway 运行正常"

    # 检查 mindbase 工具
    TOOLS_COUNT=$(curl -s http://localhost:9400/api/tools/combined | grep -o '"tools_count":[0-9]*' | head -1 | grep -o '[0-9]*')
    echo "✅ 检测到 $TOOLS_COUNT 个工具"
else
    echo "❌ Gateway 未运行"
    echo "请先运行: docker compose up -d"
    exit 1
fi

# Step 6: Claude Code MCP 注册提示
echo ""
echo "Step 6: Claude Code MCP 注册"
echo "运行以下命令将 Gateway 注册到 Claude Code："
echo ""
echo "  claude mcp add --scope user --transport sse airis-mcp-gateway http://localhost:9400/sse"
echo ""

# 完成
echo ""
echo "✅ 所有前置工作完成！"
echo ""
echo "📚 Mindbase 提供的功能："
echo "  - 知识图谱存储（entities + relations）"
echo "  - 向量化语义搜索"
echo "  - 会话记忆管理"
echo "  - 跨对话上下文保持"
echo ""
echo "🔧 下一步："
echo "  1. 注册 MCP 到 Claude Code（见上方命令）"
echo "  2. 重启 Claude Code 使配置生效"
echo "  3. 使用 mindbase 工具：store_memory, search_memories 等"
echo ""
