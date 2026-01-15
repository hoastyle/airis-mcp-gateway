#!/bin/bash
# AIRIS MCP Gateway + Ollama 诊断脚本
# 用于快速诊断 Mindbase 与 Ollama 的连接问题

set -e

echo "=== AIRIS MCP Gateway + Ollama 诊断 ==="
echo ""

# 颜色定义
GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

check_pass() {
    echo -e "${GREEN}✅ $1${NC}"
}

check_fail() {
    echo -e "${RED}❌ $1${NC}"
}

check_warn() {
    echo -e "${YELLOW}⚠️  $1${NC}"
}

FAILED=0

# 检查 1: Ollama 监听
echo "[1/6] 检查 Ollama 监听状态..."
if ss -tlnp 2>/dev/null | grep 11434 | grep -q "0.0.0.0:11434"; then
    check_pass "Ollama 监听在 0.0.0.0:11434"
elif ss -tlnp 2>/dev/null | grep 11434 | grep -q "127.0.0.1:11434"; then
    check_fail "Ollama 仅监听 127.0.0.1:11434（需要监听 0.0.0.0）"
    echo "      修复步骤:"
    echo "      1. sudo nano /etc/systemd/system/ollama.service"
    echo "      2. 添加: Environment=\"OLLAMA_HOST=0.0.0.0:11434\""
    echo "      3. sudo systemctl daemon-reload && sudo systemctl restart ollama"
    FAILED=$((FAILED + 1))
else
    check_fail "未检测到 Ollama 服务"
    echo "      请确认 Ollama 是否已安装并运行"
    FAILED=$((FAILED + 1))
fi

# 检查 2: Ollama API
echo ""
echo "[2/6] 检查 Ollama API..."
if command -v curl &> /dev/null; then
    if curl -s --connect-timeout 5 http://localhost:11434/api/version 2>/dev/null | grep -q "version"; then
        VERSION=$(curl -s http://localhost:11434/api/version | jq -r .version 2>/dev/null || echo "unknown")
        check_pass "Ollama API 正常 (版本: $VERSION)"
    else
        check_fail "Ollama API 无响应"
        FAILED=$((FAILED + 1))
    fi
else
    check_warn "curl 未安装，跳过 API 检查"
fi

# 检查 3: Docker 容器运行
echo ""
echo "[3/6] 检查 Docker 容器..."
if docker ps 2>/dev/null | grep -q "airis-mcp-gateway-core"; then
    check_pass "Docker MCP Gateway Core 运行中"

    # 检查容器健康状态
    HEALTH=$(docker inspect airis-mcp-gateway-core --format='{{.State.Health.Status}}' 2>/dev/null || echo "none")
    if [ "$HEALTH" = "healthy" ]; then
        check_pass "容器健康状态: healthy"
    elif [ "$HEALTH" = "none" ]; then
        check_warn "容器未配置健康检查"
    else
        check_warn "容器健康状态: $HEALTH"
    fi
else
    check_fail "Docker MCP Gateway Core 未运行"
    echo "      启动命令: cd /path/to/airis-mcp-gateway && docker compose up -d gateway"
    FAILED=$((FAILED + 1))
fi

# 检查 4: host.docker.internal 解析
echo ""
echo "[4/6] 检查 host.docker.internal 解析..."
if docker ps 2>/dev/null | grep -q "airis-mcp-gateway-core"; then
    RESOLVED=$(docker exec airis-mcp-gateway-core getent hosts host.docker.internal 2>/dev/null || echo "")
    if echo "$RESOLVED" | grep -q "172.18.0.1"; then
        check_pass "host.docker.internal 解析正确 → 172.18.0.1"
    else
        check_fail "host.docker.internal 解析失败或 IP 不正确"
        echo "      当前解析: ${RESOLVED:-未解析}"
        echo "      修复步骤:"
        echo "      1. 获取网关 IP: docker network inspect airis-mcp-gateway_default | jq -r '.[0].IPAM.Config[0].Gateway'"
        echo "      2. 编辑 docker-compose.yml，在 gateway 服务添加:"
        echo "         extra_hosts:"
        echo "           - \"host.docker.internal:<网关IP>\""
        echo "      3. docker compose up -d gateway"
        FAILED=$((FAILED + 1))
    fi
else
    check_warn "容器未运行，跳过 DNS 检查"
fi

# 检查 5: Mindbase 错误
echo ""
echo "[5/6] 检查 Mindbase 嵌入错误..."
if docker ps 2>/dev/null | grep -q "airis-mcp-gateway-core"; then
    ERROR_COUNT=$(docker logs airis-mcp-gateway-core 2>&1 | grep "Failed to generate embedding" | wc -l)
    if [ "$ERROR_COUNT" -eq 0 ]; then
        check_pass "Mindbase 无嵌入错误"
    else
        check_fail "Mindbase 有 $ERROR_COUNT 个嵌入错误"
        echo "      最近的错误:"
        docker logs airis-mcp-gateway-core 2>&1 | grep "Failed to generate embedding" | tail -3 | sed 's/^/      /'
        FAILED=$((FAILED + 1))
    fi
else
    check_warn "容器未运行，跳过错误检查"
fi

# 检查 6: Mindbase 工具
echo ""
echo "[6/6] 检查 Mindbase 工具..."
if command -v curl &> /dev/null && command -v jq &> /dev/null; then
    if curl -s --connect-timeout 5 http://localhost:9400/health 2>/dev/null | grep -q "ok"; then
        TOOLS_COUNT=$(curl -s http://localhost:9400/api/tools/status 2>/dev/null | jq '.servers[] | select(.name == "mindbase") | .tools_count' 2>/dev/null || echo "0")
        if [ "$TOOLS_COUNT" -eq 13 ]; then
            check_pass "Mindbase 13 个工具全部可用"
        elif [ "$TOOLS_COUNT" -gt 0 ]; then
            check_warn "Mindbase 工具部分可用 (当前: $TOOLS_COUNT/13)"
        else
            check_fail "Mindbase 工具不可用"
            FAILED=$((FAILED + 1))
        fi
    else
        check_warn "AIRIS Gateway API 未响应，跳过工具检查"
    fi
else
    check_warn "curl 或 jq 未安装，跳过工具检查"
fi

# 总结
echo ""
echo "=== 诊断完成 ==="
if [ $FAILED -eq 0 ]; then
    echo -e "${GREEN}所有检查通过！✅${NC}"
    echo ""
    echo "系统状态正常，Mindbase 应该能够正常生成嵌入。"
    exit 0
else
    echo -e "${RED}发现 $FAILED 个问题 ❌${NC}"
    echo ""
    echo "请按照上述修复步骤解决问题。"
    echo "详细文档: docs/troubleshooting/ollama-connection-fix.md"
    exit 1
fi
