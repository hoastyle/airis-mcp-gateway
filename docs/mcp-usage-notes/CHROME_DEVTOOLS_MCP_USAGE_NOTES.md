# Chrome DevTools MCP 使用注意事项

**版本**: 1.0
**最后更新**: 2025-12-29
**适用范围**: AIRIS MCP Gateway 中的 Chrome DevTools MCP 服务器

---

## 概述

Chrome DevTools MCP 是一个浏览器自动化和调试服务器，提供页面导航、元素交互、脚本执行、性能分析等功能。

**服务器信息**:
- **Runner**: npx (chrome-devtools-mcp@latest)
- **Mode**: COLD（按需启动）
- **端口**: 通过 AIRIS MCP Gateway 代理
- **工具数量**: 26 个工具

---

## 常见错误和修复

### 1. Chrome 未安装或未找到错误

#### 错误示例

```
Error: Could not find Google Chrome executable for channel 'stable' at:
 - /opt/google/chrome/chrome
```

#### 原因分析

Chrome DevTools MCP 需要系统中安装 Google Chrome 浏览器。服务器会在以下位置查找：
- Linux: `/opt/google/chrome/chrome`
- macOS: `/Applications/Google Chrome.app/Contents/MacOS/Google Chrome`
- Windows: `C:\Program Files\Google\Chrome\Application\chrome.exe`

#### 修复方法

**Linux (Debian/Ubuntu)**:

```bash
# 下载并安装 Google Chrome
wget https://dl.google.com/linux/direct/google-chrome-stable_current_amd64.deb
sudo apt install ./google-chrome-stable_current_amd64.deb

# 验证安装
google-chrome --version
```

**macOS**:

```bash
# 使用 Homebrew 安装
brew install --cask google-chrome

# 验证安装
"/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" --version
```

**Docker 环境**:

如果在 Docker 中运行，需要在 Dockerfile 中添加：

```dockerfile
# 安装 Chrome
RUN wget -q -O - https://dl-ssl.google.com/linux/linux_signing_key.pub | apt-key add - \
    && echo "deb [arch=amd64] http://dl.google.com/linux/chrome/deb/ stable main" >> /etc/apt/sources.list.d/google.list \
    && apt-get update \
    && apt-get install -y google-chrome-stable

# 安装依赖
RUN apt-get install -y libgbm1 libnss3 libatk-bridge2.0-0 libxkbcommon0 libxcomposite1 libxdamage1 libxrandr2
```

---

### 2. UID 元素未找到错误

#### 错误示例

```
Error: Element with uid 'abc123' not found on page
```

#### 原因分析

- 元素 UID 来自旧的页面快照
- 页面已导航或重新加载
- 元素已从 DOM 中移除

#### 修复方法

**步骤 1: 获取当前页面内容**

```typescript
// 导航后，Chrome DevTools MCP 会自动返回新页面快照
// 从快照中提取新的 UID
```

**步骤 2: 使用最新的 UID**

```typescript
// ❌ 错误：使用旧的 UID
mcp__airis-mcp-gateway__airis-exec({
  tool: "chrome-devtools:click",
  arguments: {
    uid: "old_uid_123"  // 页面重载后已失效
  }
})

// ✅ 正确：从最新快照获取 UID
mcp__airis-mcp-gateway__airis-exec({
  tool: "chrome-devtools:click",
  arguments: {
    uid: "new_uid_456"  // 从 navigate_page 响应中获取
  }
})
```

---

### 3. 无头模式显示问题

#### 错误示例

```
Error: Timeout waiting for page load
```

#### 原因分析

在 Docker 或无 X11 显示环境中，Chrome 可能无法启动或加载页面。

#### 修复方法

**确保无头模式配置**:

Chrome DevTools MCP 默认使用无头模式，但在某些环境中需要额外配置：

```bash
# 设置环境变量
export CHROME_FLAGS="--headless --no-sandbox --disable-gpu --disable-dev-shm-usage"
```

在 Docker Compose 中：

```yaml
services:
  api:
    environment:
      - CHROME_FLAGS=--headless --no-sandbox --disable-gpu
```

---

## Chrome DevTools MCP 工具参考

### 核心导航工具

#### navigate_page

**描述**: 导航到 URL 或在历史记录中前进/后退

**参数签名**:

```json
{
  "properties": {
    "type": {
      "type": "string",
      "enum": ["url", "back", "forward", "reload"],
      "description": "导航类型"
    },
    "url": {
      "type": "string",
      "description": "目标 URL（仅 type=url 时需要）"
    },
    "ignoreCache": {
      "type": "boolean",
      "description": "重载时是否忽略缓存"
    },
    "timeout": {
      "type": "integer",
      "description": "最大等待时间（毫秒），0 使用默认值"
    }
  }
}
```

**使用示例**:

```typescript
// 导航到 URL
mcp__airis-mcp-gateway__airis-exec({
  tool: "chrome-devtools:navigate_page",
  arguments: {
    type: "url",
    url: "https://example.com"
  }
})

// 后退
mcp__airis-mcp-gateway__airis-exec({
  tool: "chrome-devtools:navigate_page",
  arguments: {
    type: "back"
  }
})

// 强制刷新（忽略缓存）
mcp__airis-mcp-gateway__airis-exec({
  tool: "chrome-devtools:navigate_page",
  arguments: {
    type: "reload",
    ignoreCache: true
  }
})
```

---

#### list_pages

**描述**: 列出浏览器中打开的所有页面

**参数签名**:

```json
{
  "properties": {}
}
```

**使用示例**:

```typescript
mcp__airis-mcp-gateway__airis-exec({
  tool: "chrome-devtools:list_pages",
  arguments: {}
})
```

**响应示例**:

```json
{
  "pages": [
    {
      "index": 0,
      "title": "Example Domain",
      "url": "https://example.com",
      "selected": true
    },
    {
      "index": 1,
      "title": "Google",
      "url": "https://google.com",
      "selected": false
    }
  ]
}
```

---

#### new_page

**描述**: 创建新页面（标签页）

**参数签名**:

```json
{
  "properties": {}
}
```

**使用示例**:

```typescript
mcp__airis-mcp-gateway__airis-exec({
  tool: "chrome-devtools:new_page",
  arguments: {}
})
```

---

#### close_page

**描述**: 关闭指定索引的页面（不能关闭最后一个页面）

**参数签名**:

```json
{
  "properties": {
    "index": {
      "type": "integer",
      "description": "页面索引（从 list_pages 获取）"
    }
  },
  "required": ["index"]
}
```

**使用示例**:

```typescript
// 关闭索引为 1 的页面
mcp__airis-mcp-gateway__airis-exec({
  tool: "chrome-devtools:close_page",
  arguments: {
    index: 1
  }
})
```

---

### 元素交互工具

#### click

**描述**: 点击页面上的元素

**参数签名**:

```json
{
  "properties": {
    "uid": {
      "type": "string",
      "description": "元素的 UID（从页面快照获取）"
    },
    "dblClick": {
      "type": "boolean",
      "description": "是否双击，默认 false"
    }
  },
  "required": ["uid"]
}
```

**使用示例**:

```typescript
// 单击
mcp__airis-mcp-gateway__airis-exec({
  tool: "chrome-devtools:click",
  arguments: {
    uid: "element_123"
  }
})

// 双击
mcp__airis-mcp-gateway__airis-exec({
  tool: "chrome-devtools:click",
  arguments: {
    uid: "element_456",
    dblClick: true
  }
})
```

---

#### fill

**描述**: 在输入框或文本区域中输入文本，或选择 select 元素的选项

**参数签名**:

```json
{
  "properties": {
    "uid": {
      "type": "string",
      "description": "元素 UID"
    },
    "text": {
      "type": "string",
      "description": "要输入的文本"
    }
  },
  "required": ["uid", "text"]
}
```

**使用示例**:

```typescript
// 填充输入框
mcp__airis-mcp-gateway__airis-exec({
  tool: "chrome-devtools:fill",
  arguments: {
    uid: "input_username",
    text: "myusername"
  }
})

// 选择 select 元素的选项
mcp__airis-mcp-gateway__airis-exec({
  tool: "chrome-devtools:fill",
  arguments: {
    uid: "select_country",
    text: "United States"
  }
})
```

---

#### fill_form

**描述**: 一次性填写多个表单字段

**参数签名**:

```json
{
  "properties": {
    "fields": {
      "type": "array",
      "items": {
        "type": "object",
        "properties": {
          "uid": {"type": "string"},
          "text": {"type": "string"}
        }
      },
      "description": "表单字段数组"
    }
  },
  "required": ["fields"]
}
```

**使用示例**:

```typescript
mcp__airis-mcp-gateway__airis-exec({
  tool: "chrome-devtools:fill_form",
  arguments: {
    fields: [
      { uid: "input_username", text: "john_doe" },
      { uid: "input_email", text: "john@example.com" },
      { uid: "input_password", text: "secure_password" }
    ]
  }
})
```

---

#### hover

**描述**: 悬停在元素上（触发 hover 事件）

**参数签名**:

```json
{
  "properties": {
    "uid": {
      "type": "string",
      "description": "元素 UID"
    }
  },
  "required": ["uid"]
}
```

**使用示例**:

```typescript
mcp__airis-mcp-gateway__airis-exec({
  tool: "chrome-devtools:hover",
  arguments: {
    uid: "menu_item_123"
  }
})
```

---

#### drag

**描述**: 拖动元素到另一个元素

**参数签名**:

```json
{
  "properties": {
    "from_uid": {
      "type": "string",
      "description": "源元素 UID"
    },
    "to_uid": {
      "type": "string",
      "description": "目标元素 UID"
    }
  },
  "required": ["from_uid", "to_uid"]
}
```

**使用示例**:

```typescript
mcp__airis-mcp-gateway__airis-exec({
  tool: "chrome-devtools:drag",
  arguments: {
    from_uid: "draggable_item",
    to_uid: "drop_zone"
  }
})
```

---

#### press_key

**描述**: 按下键盘按键或组合键

**参数签名**:

```json
{
  "properties": {
    "key": {
      "type": "string",
      "description": "按键名称（如 'Enter', 'Tab', 'Escape'）或组合键（如 'Control+C'）"
    }
  },
  "required": ["key"]
}
```

**使用示例**:

```typescript
// 按 Enter 键
mcp__airis-mcp-gateway__airis-exec({
  tool: "chrome-devtools:press_key",
  arguments: {
    key: "Enter"
  }
})

// 组合键 Ctrl+A
mcp__airis-mcp-gateway__airis-exec({
  tool: "chrome-devtools:press_key",
  arguments: {
    key: "Control+A"
  }
})
```

---

### 脚本执行工具

#### evaluate_script

**描述**: 在当前页面中执行 JavaScript 函数，返回 JSON 序列化结果

**参数签名**:

```json
{
  "properties": {
    "function": {
      "type": "string",
      "description": "JavaScript 函数声明（可以是同步或异步）"
    },
    "args": {
      "type": "array",
      "items": {
        "type": "object",
        "properties": {
          "uid": {"type": "string"}
        }
      },
      "description": "可选的参数数组（元素 UID）"
    }
  },
  "required": ["function"]
}
```

**使用示例**:

```typescript
// 获取页面标题
mcp__airis-mcp-gateway__airis-exec({
  tool: "chrome-devtools:evaluate_script",
  arguments: {
    function: "() => { return document.title; }"
  }
})

// 异步操作
mcp__airis-mcp-gateway__airis-exec({
  tool: "chrome-devtools:evaluate_script",
  arguments: {
    function: "async () => { const res = await fetch('/api/data'); return await res.json(); }"
  }
})

// 带参数（操作特定元素）
mcp__airis-mcp-gateway__airis-exec({
  tool: "chrome-devtools:evaluate_script",
  arguments: {
    function: "(el) => { return el.innerText; }",
    args: [{ uid: "element_123" }]
  }
})
```

---

### 网络和控制台工具

#### list_network_requests

**描述**: 列出当前页面自上次导航以来的所有网络请求

**参数签名**:

```json
{
  "properties": {}
}
```

**使用示例**:

```typescript
mcp__airis-mcp-gateway__airis-exec({
  tool: "chrome-devtools:list_network_requests",
  arguments: {}
})
```

---

#### get_network_request

**描述**: 获取特定网络请求的详细信息

**参数签名**:

```json
{
  "properties": {
    "reqid": {
      "type": "string",
      "description": "请求 ID（从 list_network_requests 获取）"
    }
  }
}
```

**使用示例**:

```typescript
mcp__airis-mcp-gateway__airis-exec({
  tool: "chrome-devtools:get_network_request",
  arguments: {
    reqid: "request_123"
  }
})
```

---

#### list_console_messages

**描述**: 列出当前页面的所有控制台消息

**参数签名**:

```json
{
  "properties": {}
}
```

**使用示例**:

```typescript
mcp__airis-mcp-gateway__airis-exec({
  tool: "chrome-devtools:list_console_messages",
  arguments: {}
})
```

---

#### get_console_message

**描述**: 获取特定控制台消息的详细信息

**参数签名**:

```json
{
  "properties": {
    "msgid": {
      "type": "string",
      "description": "消息 ID（从 list_console_messages 获取）"
    }
  },
  "required": ["msgid"]
}
```

**使用示例**:

```typescript
mcp__airis-mcp-gateway__airis-exec({
  tool: "chrome-devtools:get_console_message",
  arguments: {
    msgid: "msg_456"
  }
})
```

---

### 性能分析工具

#### performance_start_trace

**描述**: 开始记录性能追踪

**参数签名**:

```json
{
  "properties": {}
}
```

**使用示例**:

```typescript
mcp__airis-mcp-gateway__airis-exec({
  tool: "chrome-devtools:performance_start_trace",
  arguments: {}
})
```

---

#### performance_stop_trace

**描述**: 停止性能追踪并返回分析结果

**参数签名**:

```json
{
  "properties": {}
}
```

**使用示例**:

```typescript
// 工作流：开始追踪 -> 执行操作 -> 停止追踪
// Step 1: 开始追踪
await mcp__airis-mcp-gateway__airis-exec({
  tool: "chrome-devtools:performance_start_trace",
  arguments: {}
})

// Step 2: 执行要分析的操作
await mcp__airis-mcp-gateway__airis-exec({
  tool: "chrome-devtools:navigate_page",
  arguments: {
    type: "url",
    url: "https://example.com"
  }
})

// Step 3: 停止追踪并获取结果
await mcp__airis-mcp-gateway__airis-exec({
  tool: "chrome-devtools:performance_stop_trace",
  arguments: {}
})
```

---

#### performance_analyze_insight

**描述**: 分析特定性能洞察的详细信息

**参数签名**:

```json
{
  "properties": {
    "insight_set_id": {
      "type": "string",
      "description": "洞察集 ID"
    },
    "insight_id": {
      "type": "string",
      "description": "具体洞察 ID"
    }
  },
  "required": ["insight_set_id", "insight_id"]
}
```

**使用示例**:

```typescript
mcp__airis-mcp-gateway__airis-exec({
  tool: "chrome-devtools:performance_analyze_insight",
  arguments: {
    insight_set_id: "set_123",
    insight_id: "insight_456"
  }
})
```

---

### 其他工具

#### emulate

**描述**: 模拟各种设备特性（设备、视口、用户代理等）

**参数签名**:

```json
{
  "properties": {
    "device": {
      "type": "string",
      "description": "设备类型（如 'iPhone 12'）"
    },
    "viewport": {
      "type": "object",
      "properties": {
        "width": {"type": "integer"},
        "height": {"type": "integer"}
      }
    },
    "userAgent": {
      "type": "string"
    }
  }
}
```

**使用示例**:

```typescript
// 模拟移动设备
mcp__airis-mcp-gateway__airis-exec({
  tool: "chrome-devtools:emulate",
  arguments: {
    device: "iPhone 12"
  }
})

// 自定义视口
mcp__airis-mcp-gateway__airis-exec({
  tool: "chrome-devtools:emulate",
  arguments: {
    viewport: {
      width: 1920,
      height: 1080
    }
  }
})
```

---

#### handle_dialog

**描述**: 处理浏览器对话框（alert、confirm、prompt）

**参数签名**:

```json
{
  "properties": {
    "action": {
      "type": "string",
      "enum": ["accept", "dismiss"],
      "description": "接受或取消对话框"
    },
    "text": {
      "type": "string",
      "description": "prompt 对话框的输入文本（可选）"
    }
  },
  "required": ["action"]
}
```

**使用示例**:

```typescript
// 接受 alert
mcp__airis-mcp-gateway__airis-exec({
  tool: "chrome-devtools:handle_dialog",
  arguments: {
    action: "accept"
  }
})

// 输入文本并接受 prompt
mcp__airis-mcp-gateway__airis-exec({
  tool: "chrome-devtools:handle_dialog",
  arguments: {
    action: "accept",
    text: "My input text"
  }
})
```

---

## 完整工具列表

| 工具名称 | 描述 | 类别 |
|---------|------|------|
| navigate_page | 导航到 URL 或历史记录 | 导航 |
| list_pages | 列出所有打开的页面 | 导航 |
| new_page | 创建新页面 | 导航 |
| close_page | 关闭页面 | 导航 |
| click | 点击元素 | 交互 |
| fill | 填充输入框 | 交互 |
| fill_form | 批量填写表单 | 交互 |
| hover | 悬停元素 | 交互 |
| drag | 拖动元素 | 交互 |
| press_key | 按键 | 交互 |
| evaluate_script | 执行 JavaScript | 脚本 |
| list_network_requests | 列出网络请求 | 网络 |
| get_network_request | 获取请求详情 | 网络 |
| list_console_messages | 列出控制台消息 | 调试 |
| get_console_message | 获取消息详情 | 调试 |
| performance_start_trace | 开始性能追踪 | 性能 |
| performance_stop_trace | 停止性能追踪 | 性能 |
| performance_analyze_insight | 分析性能洞察 | 性能 |
| emulate | 模拟设备特性 | 配置 |
| handle_dialog | 处理对话框 | 交互 |
| screenshot | 截图 | 其他 |
| select_page | 选择当前页面 | 导航 |
| scroll | 滚动页面 | 交互 |
| set_download_behavior | 设置下载行为 | 配置 |
| wait_for_element | 等待元素出现 | 同步 |
| wait_for_navigation | 等待导航完成 | 同步 |

---

## 最佳实践

### 1. 页面导航工作流

```typescript
// Step 1: 导航到页面
const navResult = await mcp__airis-mcp-gateway__airis-exec({
  tool: "chrome-devtools:navigate_page",
  arguments: {
    type: "url",
    url: "https://example.com"
  }
})

// Step 2: 从响应中提取元素 UID
const snapshot = navResult.snapshot
const submitButtonUid = snapshot.elements.find(e => e.type === 'button').uid

// Step 3: 使用最新的 UID 进行交互
await mcp__airis-mcp-gateway__airis-exec({
  tool: "chrome-devtools:click",
  arguments: {
    uid: submitButtonUid
  }
})
```

---

### 2. 表单自动化

```typescript
// 一次性填写整个表单
await mcp__airis-mcp-gateway__airis-exec({
  tool: "chrome-devtools:fill_form",
  arguments: {
    fields: [
      { uid: "username", text: "john_doe" },
      { uid: "email", text: "john@example.com" },
      { uid: "password", text: "secure_pass" }
    ]
  }
})

// 提交表单
await mcp__airis-mcp-gateway__airis-exec({
  tool: "chrome-devtools:click",
  arguments: {
    uid: "submit_button"
  }
})
```

---

### 3. 性能分析工作流

```typescript
// 开始追踪
await mcp__airis-mcp-gateway__airis-exec({
  tool: "chrome-devtools:performance_start_trace",
  arguments: {}
})

// 执行要分析的操作
await mcp__airis-mcp-gateway__airis-exec({
  tool: "chrome-devtools:navigate_page",
  arguments: {
    type: "url",
    url: "https://myapp.com/dashboard"
  }
})

// 停止追踪并获取结果
const perfResult = await mcp__airis-mcp-gateway__airis-exec({
  tool: "chrome-devtools:performance_stop_trace",
  arguments: {}
})

// 分析性能洞察
console.log(perfResult.insights)
```

---

### 4. 网络请求监控

```typescript
// 导航到页面
await mcp__airis-mcp-gateway__airis-exec({
  tool: "chrome-devtools:navigate_page",
  arguments: {
    type: "url",
    url: "https://api.example.com"
  }
})

// 获取所有网络请求
const requests = await mcp__airis-mcp-gateway__airis-exec({
  tool: "chrome-devtools:list_network_requests",
  arguments: {}
})

// 检查特定请求
const apiRequest = requests.find(r => r.url.includes('/api/data'))
const details = await mcp__airis-mcp-gateway__airis-exec({
  tool: "chrome-devtools:get_network_request",
  arguments: {
    reqid: apiRequest.reqid
  }
})
```

---

## 常见问题 FAQ

### Q1: 如何在无显示环境中运行？

**答**: Chrome DevTools MCP 默认使用无头模式，但需要确保：

```bash
# 安装无头 Chrome 依赖
sudo apt-get install -y \
  libgbm1 \
  libnss3 \
  libatk-bridge2.0-0 \
  libxkbcommon0 \
  libxcomposite1 \
  libxdamage1 \
  libxrandr2
```

---

### Q2: 如何获取元素的 UID？

**答**: UID 从页面快照中自动生成。每次导航或页面更新后，响应中会包含新的快照和 UID 列表。

```typescript
const result = await mcp__airis-mcp-gateway__airis-exec({
  tool: "chrome-devtools:navigate_page",
  arguments: { type: "url", url: "https://example.com" }
})

// result.snapshot.elements 包含所有元素的 UID
```

---

### Q3: 如何处理动态加载的内容？

**答**: 使用 `wait_for_element` 工具等待元素出现：

```typescript
await mcp__airis-mcp-gateway__airis-exec({
  tool: "chrome-devtools:wait_for_element",
  arguments: {
    selector: "#dynamic-content",
    timeout: 5000
  }
})
```

---

### Q4: 如何截图？

**答**: 使用 `screenshot` 工具：

```typescript
const screenshot = await mcp__airis-mcp-gateway__airis-exec({
  tool: "chrome-devtools:screenshot",
  arguments: {
    fullPage: true  // 截取整个页面
  }
})

// 返回 base64 编码的图片
```

---

### Q5: 如何模拟移动设备？

**答**: 使用 `emulate` 工具：

```typescript
await mcp__airis-mcp-gateway__airis-exec({
  tool: "chrome-devtools:emulate",
  arguments: {
    device: "iPhone 12 Pro"
  }
})
```

---

## 调试技巧

### 1. 启用详细日志

```bash
# 在 mcp-config.json 中设置日志级别
{
  "log": {
    "level": "debug"
  }
}
```

---

### 2. 检查 Chrome 进程

```bash
# 查看 Chrome 进程
ps aux | grep chrome

# 查看无头 Chrome 启动参数
pgrep -a chrome
```

---

### 3. 验证工具可用性

```typescript
// 列出所有 Chrome DevTools 工具
mcp__airis-mcp-gateway__airis-find({
  query: "chrome-devtools",
  server: "chrome-devtools"
})
```

---

## 相关文档

- [AIRIS MCP Gateway README](../../README.md)
- [Chrome DevTools Protocol](https://chromedevtools.github.io/devtools-protocol/)
- [Puppeteer 文档](https://pptr.dev/)

---

## 版本历史

| 版本 | 日期 | 变更说明 |
|------|------|---------|
| 1.0 | 2025-12-29 | 初始版本，记录 26 个工具的完整参数签名和使用示例 |

---

**维护者**: 自动从使用经验中提炼
**反馈**: 如发现新的使用问题，请更新本文档
