#!/bin/bash
# 恢复其他 MCP 服务器的脚本
# 用途：重新启用之前禁用的 MCP 服务器

set -e

echo "🔄 正在恢复其他 MCP 服务器..."

# 使用 Python 脚本修改配置
cat > /tmp/restore_mcps.py << 'EOF'
import json

# 读取配置文件
with open('/home/howie/.claude.json', 'r') as f:
    config = json.load(f)

# 启用所有 MCP 服务器
if 'mcpServers' in config:
    for server_name in config['mcpServers']:
        config['mcpServers'][server_name]['enabled'] = True

# 写回配置文件
with open('/home/howie/.claude.json', 'w') as f:
    json.dump(config, f, indent=2)

print("✅ 已启用所有 MCP 服务器:")
for server_name in config['mcpServers']:
    print(f"  - {server_name}")
EOF

python /tmp/restore_mcps.py

echo ""
echo "✅ 恢复完成！"
echo ""
echo "⚠️  注意：需要重启 Claude Code 使更改生效"
echo ""
