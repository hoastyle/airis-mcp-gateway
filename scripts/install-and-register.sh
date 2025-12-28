#!/bin/bash
# airis-mcp-gateway 一键安装和注册脚本
# 功能: Docker 启动 + Claude Code 注册 + 健康检查

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"
GATEWAY_PORT=9400
GATEWAY_URL="http://localhost:${GATEWAY_PORT}/sse"

# 颜色定义
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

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
    log_info "检查依赖项..."

    if ! command -v docker &> /dev/null; then
        log_error "Docker 未安装，请先安装 Docker"
        exit 1
    fi

    if ! command -v docker-compose &> /dev/null && ! docker compose version &> /dev/null; then
        log_error "Docker Compose 未安装，请先安装 Docker Compose"
        exit 1
    fi

    if ! command -v claude &> /dev/null; then
        log_error "Claude Code CLI 未安装，请先安装 Claude Code"
        exit 1
    fi

    log_success "所有依赖项已满足"
}

# 启动 Docker 服务
start_docker_services() {
    log_info "启动 Docker 服务..."

    cd "$PROJECT_ROOT"

    # 检查是否已运行
    if docker ps | grep -q "airis-mcp-gateway"; then
        log_warn "检测到 airis-mcp-gateway 已运行"
        read -p "是否重启? (y/N): " -n 1 -r
        echo
        if [[ $REPLY =~ ^[Yy]$ ]]; then
            log_info "重启服务..."
            docker compose down
            docker compose up -d
        fi
    else
        docker compose up -d
    fi

    log_success "Docker 服务启动成功"
}

# 等待服务就绪
wait_for_gateway() {
    log_info "等待 Gateway 就绪..."

    local max_attempts=30
    local attempt=0

    while [ $attempt -lt $max_attempts ]; do
        if curl -s -f "http://localhost:${GATEWAY_PORT}/api/tools/status" > /dev/null 2>&1; then
            log_success "Gateway 已就绪"
            return 0
        fi

        attempt=$((attempt + 1))
        echo -n "."
        sleep 2
    done

    echo
    log_error "Gateway 启动超时（60秒）"
    log_info "查看日志: docker logs airis-mcp-gateway"
    exit 1
}

# 健康检查
health_check() {
    log_info "执行健康检查..."

    local status=$(curl -s "http://localhost:${GATEWAY_PORT}/api/tools/status")

    if [ -z "$status" ]; then
        log_error "无法获取服务状态"
        return 1
    fi

    # 解析服务器数量
    local hot_count=$(echo "$status" | grep -o '"hot_count":[0-9]*' | cut -d':' -f2)
    local cold_count=$(echo "$status" | grep -o '"cold_count":[0-9]*' | cut -d':' -f2)

    log_success "HOT 服务器: $hot_count"
    log_success "COLD 服务器: $cold_count"

    return 0
}

# 注册到 Claude Code
register_to_claude() {
    log_info "注册到 Claude Code..."

    # 检查是否已注册
    if claude mcp list | grep -q "airis-mcp-gateway"; then
        log_warn "检测到已注册 airis-mcp-gateway"
        read -p "是否重新注册? (y/N): " -n 1 -r
        echo
        if [[ ! $REPLY =~ ^[Yy]$ ]]; then
            log_info "跳过注册"
            return 0
        fi

        log_info "移除旧注册..."
        claude mcp remove airis-mcp-gateway || true
    fi

    log_info "执行注册..."
    claude mcp add --scope user --transport sse airis-mcp-gateway "$GATEWAY_URL"

    log_success "注册成功"
}

# 显示下一步提示
show_next_steps() {
    echo
    echo "========================================"
    echo -e "${GREEN}安装完成！${NC}"
    echo "========================================"
    echo
    echo "🚀 下一步操作:"
    echo
    echo "1. 验证工具可用性:"
    echo "   ${BLUE}bash scripts/verify-tools.sh${NC}"
    echo
    echo "2. 查看服务状态:"
    echo "   ${BLUE}curl http://localhost:${GATEWAY_PORT}/api/tools/status | jq${NC}"
    echo
    echo "3. 查看日志:"
    echo "   ${BLUE}docker logs -f airis-mcp-gateway${NC}"
    echo
    echo "4. 在 Claude Code 中测试:"
    echo "   ${BLUE}启动 Claude Code 并调用任意 MCP 工具${NC}"
    echo
    echo "========================================"
}

# 主流程
main() {
    echo "========================================"
    echo "  airis-mcp-gateway 安装和注册脚本"
    echo "========================================"
    echo

    check_dependencies
    start_docker_services
    wait_for_gateway
    health_check
    register_to_claude
    show_next_steps
}

main "$@"
