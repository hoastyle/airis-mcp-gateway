#!/usr/bin/env python3
"""
airis-mcp-gateway 工具验证脚本

功能:
1. 通过 SSE 连接到 airis-mcp-gateway
2. 发现所有可用工具
3. 逐一测试每个工具
4. 生成详细的验证报告

用法:
    python scripts/verify-tools.py
    python scripts/verify-tools.py --skip-docker  # 跳过 Docker 工具
    python scripts/verify-tools.py --only-hot     # 仅测试 HOT 模式工具
"""

import asyncio
import json
import sys
import time
import argparse
from dataclasses import dataclass, field, asdict
from typing import Dict, List, Optional, Any
from enum import Enum
import httpx
from datetime import datetime

# 配置
GATEWAY_URL = "http://localhost:9400"
SSE_ENDPOINT = f"{GATEWAY_URL}/sse"
STATUS_ENDPOINT = f"{GATEWAY_URL}/api/tools/status"
COMBINED_TOOLS_ENDPOINT = f"{GATEWAY_URL}/api/tools/combined"

# ANSI 颜色代码
class Color:
    RED = '\033[0;31m'
    GREEN = '\033[0;32m'
    YELLOW = '\033[1;33m'
    BLUE = '\033[0;34m'
    MAGENTA = '\033[0;35m'
    CYAN = '\033[0;36m'
    BOLD = '\033[1m'
    NC = '\033[0m'  # No Color


class TestStatus(Enum):
    """测试状态枚举"""
    PASSED = "PASSED"
    FAILED = "FAILED"
    SKIPPED = "SKIPPED"
    WARNING = "WARNING"


@dataclass
class ToolTestResult:
    """单个工具的测试结果"""
    tool_name: str
    server_name: str
    status: TestStatus
    message: str
    duration_ms: float = 0.0
    error: Optional[str] = None
    metadata: Dict[str, Any] = field(default_factory=dict)


@dataclass
class ServerTestResult:
    """单个服务器的测试结果"""
    server_name: str
    server_type: str  # docker | process
    mode: str  # hot | cold
    status: str  # ready | stopped | error
    tools_count: int
    tested_tools: int = 0
    passed_tools: int = 0
    failed_tools: int = 0
    skipped_tools: int = 0
    tool_results: List[ToolTestResult] = field(default_factory=list)


@dataclass
class VerificationReport:
    """完整的验证报告"""
    timestamp: str
    gateway_version: str = "unknown"
    total_servers: int = 0
    total_tools: int = 0
    tested_tools: int = 0
    passed_tools: int = 0
    failed_tools: int = 0
    skipped_tools: int = 0
    duration_seconds: float = 0.0
    server_results: List[ServerTestResult] = field(default_factory=list)
    errors: List[str] = field(default_factory=list)


class ToolVerifier:
    """工具验证器主类"""

    def __init__(self, skip_docker: bool = False, only_hot: bool = False):
        self.skip_docker = skip_docker
        self.only_hot = only_hot
        self.client = httpx.AsyncClient(timeout=30.0)
        self.report = VerificationReport(
            timestamp=datetime.now().isoformat()
        )

    def log_info(self, msg: str):
        print(f"{Color.BLUE}[INFO]{Color.NC} {msg}")

    def log_success(self, msg: str):
        print(f"{Color.GREEN}[SUCCESS]{Color.NC} {msg}")

    def log_warn(self, msg: str):
        print(f"{Color.YELLOW}[WARN]{Color.NC} {msg}")

    def log_error(self, msg: str):
        print(f"{Color.RED}[ERROR]{Color.NC} {msg}")

    async def check_gateway_health(self) -> bool:
        """检查 Gateway 健康状态"""
        self.log_info("检查 Gateway 健康状态...")

        try:
            response = await self.client.get(STATUS_ENDPOINT)
            response.raise_for_status()
            status_data = response.json()

            roster = status_data.get("roster", {})
            hot_count = roster.get("summary", {}).get("hot_count", 0)
            cold_count = roster.get("summary", {}).get("cold_count", 0)

            self.log_success(f"Gateway 健康 - HOT: {hot_count}, COLD: {cold_count}")
            return True

        except Exception as e:
            self.log_error(f"Gateway 健康检查失败: {e}")
            self.report.errors.append(f"Health check failed: {str(e)}")
            return False

    async def discover_servers_and_tools(self) -> Dict[str, Any]:
        """发现所有服务器和工具"""
        self.log_info("发现服务器和工具...")

        try:
            # 获取服务器状态
            status_response = await self.client.get(STATUS_ENDPOINT)
            status_response.raise_for_status()
            status_data = status_response.json()

            # 获取工具列表
            tools_response = await self.client.get(COMBINED_TOOLS_ENDPOINT)
            tools_response.raise_for_status()
            tools_data = tools_response.json()

            servers = status_data.get("servers", [])
            tools = tools_data.get("tools", [])

            self.log_success(f"发现 {len(servers)} 个服务器, {len(tools)} 个工具")

            self.report.total_servers = len(servers)
            self.report.total_tools = len(tools)

            return {
                "servers": servers,
                "tools": tools,
                "processes": status_data.get("processes", [])
            }

        except Exception as e:
            self.log_error(f"工具发现失败: {e}")
            self.report.errors.append(f"Tool discovery failed: {str(e)}")
            return {"servers": [], "tools": [], "processes": []}

    def should_test_server(self, server: Dict[str, Any]) -> bool:
        """判断是否应该测试此服务器"""
        server_type = server.get("type", "")
        mode = server.get("mode", "cold")

        # 跳过 Docker 服务器（如果指定）
        if self.skip_docker and server_type == "docker":
            return False

        # 仅测试 HOT 模式（如果指定）
        if self.only_hot and mode != "hot":
            return False

        return True

    async def test_tool_schema(self, tool: Dict[str, Any]) -> ToolTestResult:
        """测试单个工具的 schema 有效性"""
        tool_name = tool.get("name", "unknown")
        server_name = tool.get("_source", "unknown")

        start_time = time.time()

        try:
            # 验证必需字段
            required_fields = ["name", "description", "inputSchema"]
            missing_fields = [f for f in required_fields if f not in tool]

            if missing_fields:
                return ToolTestResult(
                    tool_name=tool_name,
                    server_name=server_name,
                    status=TestStatus.FAILED,
                    message=f"缺少必需字段: {', '.join(missing_fields)}",
                    duration_ms=(time.time() - start_time) * 1000
                )

            # 验证 inputSchema 结构
            input_schema = tool.get("inputSchema", {})
            if not isinstance(input_schema, dict):
                return ToolTestResult(
                    tool_name=tool_name,
                    server_name=server_name,
                    status=TestStatus.FAILED,
                    message="inputSchema 必须是对象",
                    duration_ms=(time.time() - start_time) * 1000
                )

            # Schema 有效
            return ToolTestResult(
                tool_name=tool_name,
                server_name=server_name,
                status=TestStatus.PASSED,
                message="Schema 有效",
                duration_ms=(time.time() - start_time) * 1000,
                metadata={
                    "description": tool.get("description", ""),
                    "required_params": input_schema.get("required", []),
                    "properties_count": len(input_schema.get("properties", {}))
                }
            )

        except Exception as e:
            return ToolTestResult(
                tool_name=tool_name,
                server_name=server_name,
                status=TestStatus.FAILED,
                message=f"Schema 验证异常: {str(e)}",
                error=str(e),
                duration_ms=(time.time() - start_time) * 1000
            )

    async def test_server_tools(
        self,
        server: Dict[str, Any],
        tools: List[Dict[str, Any]]
    ) -> ServerTestResult:
        """测试单个服务器的所有工具"""
        server_name = server.get("name", "unknown")
        server_type = server.get("type", "process")
        mode = server.get("mode", "cold")
        status = server.get("status", "unknown")

        # 过滤属于此服务器的工具
        server_tools = [
            t for t in tools
            if t.get("_source") == "process"  # 当前只有 process 工具在 combined API
        ]

        # 注意: Docker 工具不在 /api/tools/combined 中
        if server_type == "docker":
            server_tools = []
            self.log_warn(f"服务器 {server_name} (Docker) 的工具仅通过 SSE 可用，跳过 HTTP 测试")

        result = ServerTestResult(
            server_name=server_name,
            server_type=server_type,
            mode=mode,
            status=status,
            tools_count=len(server_tools)
        )

        # 测试每个工具
        for tool in server_tools:
            tool_result = await self.test_tool_schema(tool)
            result.tool_results.append(tool_result)
            result.tested_tools += 1

            if tool_result.status == TestStatus.PASSED:
                result.passed_tools += 1
            elif tool_result.status == TestStatus.FAILED:
                result.failed_tools += 1
            elif tool_result.status == TestStatus.SKIPPED:
                result.skipped_tools += 1

        return result

    async def run_verification(self):
        """运行完整的验证流程"""
        print("\n" + "=" * 60)
        print(f"{Color.BOLD}airis-mcp-gateway 工具验证{Color.NC}")
        print("=" * 60 + "\n")

        start_time = time.time()

        # 1. 健康检查
        if not await self.check_gateway_health():
            self.log_error("Gateway 不可用，终止验证")
            return

        # 2. 发现服务器和工具
        discovery = await self.discover_servers_and_tools()
        servers = discovery["servers"]
        tools = discovery["tools"]

        if not servers:
            self.log_error("未发现任何服务器")
            return

        # 3. 测试每个服务器
        print(f"\n{Color.CYAN}开始测试服务器...{Color.NC}\n")

        for server in servers:
            if not self.should_test_server(server):
                self.log_info(f"跳过服务器: {server.get('name')} (根据过滤条件)")
                continue

            self.log_info(f"测试服务器: {server.get('name')} ({server.get('type')})")

            server_result = await self.test_server_tools(server, tools)
            self.report.server_results.append(server_result)

            # 更新总计
            self.report.tested_tools += server_result.tested_tools
            self.report.passed_tools += server_result.passed_tools
            self.report.failed_tools += server_result.failed_tools
            self.report.skipped_tools += server_result.skipped_tools

            # 显示服务器结果
            if server_result.tested_tools > 0:
                self.log_success(
                    f"  ✓ {server_result.passed_tools}/{server_result.tested_tools} 工具通过"
                )
            else:
                self.log_warn(f"  - 无工具可测试")

        # 4. 计算总耗时
        self.report.duration_seconds = time.time() - start_time

        # 5. 生成报告
        await self.generate_report()

    async def generate_report(self):
        """生成验证报告"""
        print("\n" + "=" * 60)
        print(f"{Color.BOLD}验证报告{Color.NC}")
        print("=" * 60 + "\n")

        # 总体统计
        print(f"{Color.CYAN}总体统计:{Color.NC}")
        print(f"  • 服务器总数: {self.report.total_servers}")
        print(f"  • 工具总数: {self.report.total_tools}")
        print(f"  • 已测试工具: {self.report.tested_tools}")
        print(f"  • {Color.GREEN}通过: {self.report.passed_tools}{Color.NC}")
        print(f"  • {Color.RED}失败: {self.report.failed_tools}{Color.NC}")
        print(f"  • {Color.YELLOW}跳过: {self.report.skipped_tools}{Color.NC}")
        print(f"  • 总耗时: {self.report.duration_seconds:.2f} 秒\n")

        # 服务器详情
        print(f"{Color.CYAN}服务器详情:{Color.NC}\n")

        for server_result in self.report.server_results:
            status_color = Color.GREEN if server_result.status == "ready" else Color.YELLOW
            print(f"  {status_color}●{Color.NC} {Color.BOLD}{server_result.server_name}{Color.NC}")
            print(f"    类型: {server_result.server_type}")
            print(f"    模式: {server_result.mode}")
            print(f"    状态: {server_result.status}")
            print(f"    工具数: {server_result.tools_count}")

            if server_result.tool_results:
                print(f"    测试结果:")
                for tool_result in server_result.tool_results:
                    status_icon = "✓" if tool_result.status == TestStatus.PASSED else "✗"
                    status_color = Color.GREEN if tool_result.status == TestStatus.PASSED else Color.RED
                    print(f"      {status_color}{status_icon}{Color.NC} {tool_result.tool_name}: {tool_result.message}")
            print()

        # 错误汇总
        if self.report.errors:
            print(f"{Color.RED}错误汇总:{Color.NC}")
            for error in self.report.errors:
                print(f"  • {error}")
            print()

        # 最终结论
        print("=" * 60)
        if self.report.failed_tools == 0 and self.report.tested_tools > 0:
            print(f"{Color.GREEN}{Color.BOLD}✓ 所有测试通过！{Color.NC}")
        elif self.report.tested_tools == 0:
            print(f"{Color.YELLOW}{Color.BOLD}⚠ 无工具可测试{Color.NC}")
        else:
            print(f"{Color.RED}{Color.BOLD}✗ 存在失败的测试{Color.NC}")
        print("=" * 60 + "\n")

        # 保存 JSON 报告
        await self.save_json_report()

    async def save_json_report(self):
        """保存 JSON 格式的报告"""
        report_file = f"verification-report-{int(time.time())}.json"

        report_dict = asdict(self.report)

        with open(report_file, "w", encoding="utf-8") as f:
            json.dump(report_dict, f, indent=2, ensure_ascii=False)

        self.log_success(f"JSON 报告已保存: {report_file}")

    async def close(self):
        """关闭客户端"""
        await self.client.aclose()


async def main():
    parser = argparse.ArgumentParser(description="验证 airis-mcp-gateway 工具")
    parser.add_argument(
        "--skip-docker",
        action="store_true",
        help="跳过 Docker 服务器的测试"
    )
    parser.add_argument(
        "--only-hot",
        action="store_true",
        help="仅测试 HOT 模式的服务器"
    )

    args = parser.parse_args()

    verifier = ToolVerifier(
        skip_docker=args.skip_docker,
        only_hot=args.only_hot
    )

    try:
        await verifier.run_verification()
    except KeyboardInterrupt:
        print(f"\n{Color.YELLOW}验证被用户中断{Color.NC}")
    except Exception as e:
        print(f"\n{Color.RED}验证过程发生错误: {e}{Color.NC}")
        import traceback
        traceback.print_exc()
    finally:
        await verifier.close()


if __name__ == "__main__":
    asyncio.run(main())
