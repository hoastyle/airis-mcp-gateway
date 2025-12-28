#!/bin/bash
# airis-mcp-gateway 快速验证脚本
# 简化版本，使用 curl 和 jq 进行基本验证

set -e

GATEWAY_URL="http://localhost:9400"

# 颜色定义
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
BOLD='\033[1m'
NC='\033[0m'

log_info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

log_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

log_warn() {
    echo -e "${YELLOW}[WARN]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# 检查依赖
check_dependencies() {
    if ! command -v curl &> /dev/null; then
        log_error "curl 未安装"
        exit 1
    fi

    if ! command -v jq &> /dev/null; then
        log_warn "jq 未安装，输出将不会格式化"
    fi
}

# 健康检查
health_check() {
    log_info "检查 Gateway 健康状态..."

    if ! curl -sf "${GATEWAY_URL}/api/tools/status" > /dev/null; then
        log_error "Gateway 不可访问 (${GATEWAY_URL})"
        log_info "请确认服务已启动: docker ps | grep airis-mcp-gateway"
        exit 1
    fi

    log_success "Gateway 可访问"
}

# 获取服务器统计
get_server_stats() {
    log_info "获取服务器统计..."

    local response=$(curl -s "${GATEWAY_URL}/api/tools/status")

    if command -v jq &> /dev/null; then
        local hot_count=$(echo "$response" | jq -r '.roster.summary.hot_count // 0')
        local cold_count=$(echo "$response" | jq -r '.roster.summary.cold_count // 0')
        local total=$((hot_count + cold_count))

        echo -e "${CYAN}服务器统计:${NC}"
        echo "  • HOT 模式服务器: ${hot_count}"
        echo "  • COLD 模式服务器: ${cold_count}"
        echo "  • 总计: ${total}"
    else
        echo "$response"
    fi
}

# 列举工具
list_tools() {
    log_info "列举可用工具..."

    local response=$(curl -s "${GATEWAY_URL}/api/tools/combined")

    if command -v jq &> /dev/null; then
        local tools_count=$(echo "$response" | jq '.tools_count // 0')

        echo -e "${CYAN}工具统计:${NC}"
        echo "  • 可用工具数: ${tools_count}"
        echo ""
        echo -e "${CYAN}工具列表:${NC}"

        echo "$response" | jq -r '.tools[] | "  • \(.name) (\(._source))"'
    else
        echo "$response"
    fi
}

# 测试工具 Schema
test_tool_schemas() {
    log_info "验证工具 Schema..."

    local response=$(curl -s "${GATEWAY_URL}/api/tools/combined")

    if command -v jq &> /dev/null; then
        local passed=0
        local failed=0

        # 使用数组而不是管道到 while 循环
        local tools_array=$(echo "$response" | jq -r '.tools[] | @base64')

        for tool_b64 in $tools_array; do
            local tool=$(echo "$tool_b64" | base64 -d)
            local name=$(echo "$tool" | jq -r '.name')
            local has_schema=$(echo "$tool" | jq 'has("inputSchema")')
            local has_desc=$(echo "$tool" | jq 'has("description")')

            if [ "$has_schema" = "true" ] && [ "$has_desc" = "true" ]; then
                echo -e "  ${GREEN}✓${NC} ${name}"
                ((passed++))
            else
                echo -e "  ${RED}✗${NC} ${name} (缺少必需字段)"
                ((failed++))
            fi
        done

        echo ""
        if [ $failed -eq 0 ]; then
            log_success "所有工具 Schema 有效 (${passed}/${passed})"
        else
            log_warn "部分工具 Schema 无效 (通过: ${passed}, 失败: ${failed})"
        fi
    else
        log_warn "需要 jq 才能验证 Schema"
    fi
}

# 显示服务器详情
show_server_details() {
    log_info "服务器详情..."

    local response=$(curl -s "${GATEWAY_URL}/api/tools/status")

    if command -v jq &> /dev/null; then
        echo -e "${CYAN}Process 服务器:${NC}"

        echo "$response" | jq -r '.processes[] | select(.enabled == true) |
            "\n  • \(.name)\n    类型: \(.type)\n    模式: \(.mode)\n    状态: \(.state)\n    工具数: \(.tools_count)"'
    else
        echo "$response"
    fi
}

# 主流程
main() {
    echo ""
    echo "========================================"
    echo -e "  ${BOLD}airis-mcp-gateway 快速验证${NC}"
    echo "========================================"
    echo ""

    check_dependencies
    health_check

    echo ""
    get_server_stats

    echo ""
    list_tools

    echo ""
    test_tool_schemas

    echo ""
    show_server_details

    echo ""
    echo "========================================"
    echo -e "${GREEN}${BOLD}验证完成${NC}"
    echo "========================================"
    echo ""
    echo "💡 提示:"
    echo "  • 详细验证: python scripts/verify-tools.py"
    echo "  • 查看日志: docker logs -f airis-mcp-gateway"
    echo "  • 服务状态: curl ${GATEWAY_URL}/api/tools/status | jq"
    echo ""
}

main "$@"
