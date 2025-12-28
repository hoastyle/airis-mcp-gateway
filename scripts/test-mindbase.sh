#!/bin/bash
# MindBase 完整功能验证脚本
# 通过 Docker Gateway 直接调用 MindBase 工具

set -e

GATEWAY_URL="http://localhost:9390"
GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[0;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

echo "========================================"
echo "  MindBase 功能完整验证"
echo "========================================"
echo ""

# 检查 Gateway 是否可访问
echo -e "${BLUE}[INFO]${NC} 检查 Docker Gateway 健康状态..."
if curl -sf "$GATEWAY_URL/health" > /dev/null 2>&1; then
    echo -e "${GREEN}[SUCCESS]${NC} Gateway 可访问"
else
    echo -e "${RED}[ERROR]${NC} Gateway 不可访问"
    exit 1
fi
echo ""

# 检查 mindbase 服务器状态
echo -e "${BLUE}[INFO]${NC} 检查 mindbase 服务器状态..."
STATUS=$(curl -sf "$GATEWAY_URL/servers/mindbase/status" | jq -r '.status' 2>/dev/null || echo "unknown")
echo -e "${BLUE}状态:${NC} $STATUS"
echo ""

# 测试 1: Session List (基础功能)
echo "========================================"
echo "测试 1: Session List (基础功能)"
echo "========================================"
RESULT=$(curl -sf -X POST "$GATEWAY_URL/tools/call" \
  -H "Content-Type: application/json" \
  -d '{
    "server": "mindbase",
    "tool": "session_list",
    "arguments": {}
  }' 2>&1)

if [ $? -eq 0 ]; then
    echo -e "${GREEN}✓${NC} session_list 调用成功"
    echo "$RESULT" | jq '.' 2>/dev/null || echo "$RESULT"
else
    echo -e "${RED}✗${NC} session_list 调用失败"
    echo "$RESULT"
fi
echo ""

# 测试 2: Memory List (基础功能)
echo "========================================"
echo "测试 2: Memory List (基础功能)"
echo "========================================"
RESULT=$(curl -sf -X POST "$GATEWAY_URL/tools/call" \
  -H "Content-Type: application/json" \
  -d '{
    "server": "mindbase",
    "tool": "memory_list",
    "arguments": {}
  }' 2>&1)

if [ $? -eq 0 ]; then
    echo -e "${GREEN}✓${NC} memory_list 调用成功"
    echo "$RESULT" | jq '.' 2>/dev/null || echo "$RESULT"
else
    echo -e "${RED}✗${NC} memory_list 调用失败"
    echo "$RESULT"
fi
echo ""

# 测试 3: Memory Write (高级功能 - 需要 Ollama)
echo "========================================"
echo "测试 3: Memory Write (带 Embedding)"
echo "========================================"
RESULT=$(curl -sf -X POST "$GATEWAY_URL/tools/call" \
  -H "Content-Type: application/json" \
  -d '{
    "server": "mindbase",
    "tool": "memory_write",
    "arguments": {
      "name": "test-memory-1",
      "content": "Airis MCP Gateway 是一个混合 MCP 多路复用器，通过 Docker Gateway 和 ProcessManager 路由工具。它支持动态 MCP 模式，可以大幅减少 token 使用。"
    }
  }' 2>&1)

if [ $? -eq 0 ]; then
    echo -e "${GREEN}✓${NC} memory_write 调用成功"
    echo "$RESULT" | jq '.' 2>/dev/null || echo "$RESULT"
    MEMORY_WRITE_SUCCESS=true
else
    echo -e "${RED}✗${NC} memory_write 调用失败"
    echo "$RESULT"
    MEMORY_WRITE_SUCCESS=false
fi
echo ""

# 测试 4: Memory Write (第二条记录)
if [ "$MEMORY_WRITE_SUCCESS" = true ]; then
    echo "========================================"
    echo "测试 4: Memory Write (第二条记录)"
    echo "========================================"
    RESULT=$(curl -sf -X POST "$GATEWAY_URL/tools/call" \
      -H "Content-Type: application/json" \
      -d '{
        "server": "mindbase",
        "tool": "memory_write",
        "arguments": {
          "name": "test-memory-2",
          "content": "MindBase 是一个提供记忆管理和语义搜索的 MCP 服务器。它使用 PostgreSQL 的 pgvector 扩展来存储和检索向量嵌入。"
        }
      }' 2>&1)

    if [ $? -eq 0 ]; then
        echo -e "${GREEN}✓${NC} memory_write (第二条) 调用成功"
        echo "$RESULT" | jq '.' 2>/dev/null || echo "$RESULT"
    else
        echo -e "${RED}✗${NC} memory_write (第二条) 调用失败"
        echo "$RESULT"
    fi
    echo ""
fi

# 测试 5: Memory Read
if [ "$MEMORY_WRITE_SUCCESS" = true ]; then
    echo "========================================"
    echo "测试 5: Memory Read"
    echo "========================================"
    RESULT=$(curl -sf -X POST "$GATEWAY_URL/tools/call" \
      -H "Content-Type: application/json" \
      -d '{
        "server": "mindbase",
        "tool": "memory_read",
        "arguments": {
          "name": "test-memory-1"
        }
      }' 2>&1)

    if [ $? -eq 0 ]; then
        echo -e "${GREEN}✓${NC} memory_read 调用成功"
        echo "$RESULT" | jq '.' 2>/dev/null || echo "$RESULT"
    else
        echo -e "${RED}✗${NC} memory_read 调用失败"
        echo "$RESULT"
    fi
    echo ""
fi

# 测试 6: Memory Search (语义搜索)
if [ "$MEMORY_WRITE_SUCCESS" = true ]; then
    echo "========================================"
    echo "测试 6: Memory Search (语义搜索)"
    echo "========================================"
    RESULT=$(curl -sf -X POST "$GATEWAY_URL/tools/call" \
      -H "Content-Type: application/json" \
      -d '{
        "server": "mindbase",
        "tool": "memory_search",
        "arguments": {
          "query": "什么是网关和路由",
          "limit": 3
        }
      }' 2>&1)

    if [ $? -eq 0 ]; then
        echo -e "${GREEN}✓${NC} memory_search 调用成功"
        echo "$RESULT" | jq '.' 2>/dev/null || echo "$RESULT"
    else
        echo -e "${RED}✗${NC} memory_search 调用失败"
        echo "$RESULT"
    fi
    echo ""
fi

# 测试 7: Session Create
echo "========================================"
echo "测试 7: Session Create"
echo "========================================"
RESULT=$(curl -sf -X POST "$GATEWAY_URL/tools/call" \
  -H "Content-Type: application/json" \
  -d '{
    "server": "mindbase",
    "tool": "session_create",
    "arguments": {
      "name": "test-session-1",
      "description": "MindBase 功能验证测试会话"
    }
  }' 2>&1)

if [ $? -eq 0 ]; then
    echo -e "${GREEN}✓${NC} session_create 调用成功"
    echo "$RESULT" | jq '.' 2>/dev/null || echo "$RESULT"
    SESSION_ID=$(echo "$RESULT" | jq -r '.session.id' 2>/dev/null)
    SESSION_CREATE_SUCCESS=true
else
    echo -e "${RED}✗${NC} session_create 调用失败"
    echo "$RESULT"
    SESSION_CREATE_SUCCESS=false
fi
echo ""

# 测试 8: Conversation Save
if [ "$SESSION_CREATE_SUCCESS" = true ] && [ -n "$SESSION_ID" ] && [ "$SESSION_ID" != "null" ]; then
    echo "========================================"
    echo "测试 8: Conversation Save"
    echo "========================================"
    RESULT=$(curl -sf -X POST "$GATEWAY_URL/tools/call" \
      -H "Content-Type: application/json" \
      -d "{
        \"server\": \"mindbase\",
        \"tool\": \"conversation_save\",
        \"arguments\": {
          \"sessionId\": $SESSION_ID,
          \"role\": \"user\",
          \"content\": \"请帮我测试 MindBase 的所有功能\"
        }
      }" 2>&1)

    if [ $? -eq 0 ]; then
        echo -e "${GREEN}✓${NC} conversation_save 调用成功"
        echo "$RESULT" | jq '.' 2>/dev/null || echo "$RESULT"
    else
        echo -e "${RED}✗${NC} conversation_save 调用失败"
        echo "$RESULT"
    fi
    echo ""
fi

# 清理测试数据
echo "========================================"
echo "清理测试数据"
echo "========================================"
if [ "$MEMORY_WRITE_SUCCESS" = true ]; then
    echo -e "${BLUE}[INFO]${NC} 删除测试记忆..."
    curl -sf -X POST "$GATEWAY_URL/tools/call" \
      -H "Content-Type: application/json" \
      -d '{
        "server": "mindbase",
        "tool": "memory_delete",
        "arguments": {"name": "test-memory-1"}
      }' > /dev/null 2>&1

    curl -sf -X POST "$GATEWAY_URL/tools/call" \
      -H "Content-Type: application/json" \
      -d '{
        "server": "mindbase",
        "tool": "memory_delete",
        "arguments": {"name": "test-memory-2"}
      }' > /dev/null 2>&1

    echo -e "${GREEN}✓${NC} 测试数据已清理"
fi
echo ""

echo "========================================"
echo "验证完成"
echo "========================================"
