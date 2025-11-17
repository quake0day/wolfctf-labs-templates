# 学生行为时间线子系统开发报告

## 1. 系统概述

Student Behavior Timeline（学生行为时间线）是Wolverine实验室管理系统的一个重要子系统，旨在为教师提供对学生在实验室环境中行为的深度洞察。该系统通过语义分析技术，将原始的终端输入转化为有意义的、人类可读的行为描述，帮助教师了解学生的学习进度、遇到的问题以及技能掌握情况。

### 1.1 核心价值

- **从原始数据到语义理解**：将键盘输入如 `l`, `s`, `Enter` 转换为"学生执行了ls命令以查看目录内容"
- **多工具状态感知**：自动检测学生是否进入vim、gdb、python等交互式工具
- **行为模式识别**：识别编程、调试、文件操作等不同类型的活动
- **风险评估**：对危险操作（如rm -rf、sudo）提供预警

### 1.2 支持的终端类型

| 终端类型 | 容器技术 | 语义分析支持 | 输出检测 |
|---------|---------|-------------|---------|
| xterm.js | Docker | ✅ 完整支持 | ✅ 支持 |
| Guacamole | LXC | ✅ 完整支持 | ❌ 不支持 |

## 2. 系统架构

```
┌─────────────────┐     ┌──────────────────┐     ┌─────────────────┐
│   终端组件      │     │   语义分析引擎    │     │   遥测服务      │
│ (xterm/Guac)   │ ──> │ (terminalSemantics)│ ──> │  (telemetry)   │
└─────────────────┘     └──────────────────┘     └─────────────────┘
        │                        │                        │
        │                        │                        │
        v                        v                        v
   键盘输入              状态机处理              事件存储
   终端输出              意图分类               仪表板展示
```

## 3. 核心功能模块

### 3.1 终端语义分析引擎 (`terminalSemantics.ts`)

这是系统的核心组件，负责将原始输入转换为语义事件。

#### 3.1.1 命令意图识别

系统内置了180+常用Linux命令的语义映射：

```typescript
const COMMAND_INTENTS: Record<string, CommandIntent> = {
  // 文件系统操作
  ls: { intent: 'list_directory', category: 'file_system', description: 'list directory contents', riskLevel: 'safe' },
  cd: { intent: 'change_directory', category: 'file_system', description: 'change working directory', riskLevel: 'safe' },
  rm: { intent: 'remove_file', category: 'file_system', description: 'remove files or directories', riskLevel: 'dangerous' },

  // Git操作
  git: { intent: 'version_control', category: 'git', description: 'version control operations', riskLevel: 'moderate' },

  // 编译调试
  gcc: { intent: 'compile_c', category: 'compilation', description: 'compile C code', riskLevel: 'safe' },
  gdb: { intent: 'debug_program', category: 'debugging', description: 'debug program', riskLevel: 'safe' },

  // 容器化
  docker: { intent: 'container_management', category: 'containerization', description: 'manage containers', riskLevel: 'moderate' },

  // 更多...
};
```

**支持的命令类别**：
- 文件系统：ls, cd, cp, mv, rm, mkdir, chmod, chown等
- 进程管理：ps, top, kill, htop, systemctl等
- 网络工具：ping, curl, wget, ssh, netstat, ifconfig等
- Git操作：add, commit, push, pull, branch, merge等
- 编译构建：gcc, g++, make, cmake, cargo, npm, pip等
- 调试工具：gdb, valgrind, strace, ltrace等
- 文本处理：grep, sed, awk, sort, uniq, cut等
- 压缩归档：tar, gzip, zip, unzip等
- 环境配置：export, alias, source, env等
- 安全操作：passwd, sudo, su, chmod, gpg等

#### 3.1.2 多工具状态机

系统能够检测学生进入不同的交互式工具，并相应地分析内部命令：

**支持的模式**：
- `shell` - 默认的命令行模式
- `vim` / `nano` - 文本编辑器模式
- `gdb` - GNU调试器模式
- `python` / `node` - REPL交互模式
- `mysql` / `psql` / `redis` - 数据库客户端模式
- `less` / `man` - 分页器模式

**Vim命令分析**（40+命令）：

```typescript
const VIM_COMMANDS: Record<string, { intent: string; description: string }> = {
  w: { intent: 'save_file', description: 'save current file' },
  wq: { intent: 'save_and_quit', description: 'save file and quit vim' },
  q: { intent: 'quit', description: 'quit vim' },
  'q!': { intent: 'force_quit', description: 'force quit without saving' },
  s: { intent: 'substitute', description: 'find and replace text' },
  set: { intent: 'configure', description: 'configure vim settings' },
  split: { intent: 'split_window', description: 'split window horizontally' },
  vsplit: { intent: 'vertical_split', description: 'split window vertically' },
  // 更多...
};
```

**GDB命令分析**（40+命令）：

```typescript
const GDB_COMMANDS: Record<string, { intent: string; description: string }> = {
  run: { intent: 'run_program', description: 'start program execution' },
  break: { intent: 'set_breakpoint', description: 'set breakpoint' },
  'b': { intent: 'set_breakpoint', description: 'set breakpoint (short)' },
  continue: { intent: 'continue_execution', description: 'continue program execution' },
  step: { intent: 'step_into', description: 'step into function' },
  next: { intent: 'step_over', description: 'step over function call' },
  print: { intent: 'print_value', description: 'print variable value' },
  backtrace: { intent: 'show_backtrace', description: 'show call stack' },
  info: { intent: 'show_info', description: 'show program information' },
  // 更多...
};
```

#### 3.1.3 待定模式切换机制

为了避免误判（例如当gdb未安装时），系统实现了基于输出检测的待定模式切换：

```typescript
private checkPendingModeSwitch(): void {
  const output = this.state.outputBuffer;

  // 错误模式检测
  const errorPatterns = [
    /command not found/i,
    /not installed/i,
    /Permission denied/i,
    /No such file or directory/i,
    /bash:.*not found/i,
  ];

  for (const pattern of errorPatterns) {
    if (pattern.test(output)) {
      // 命令失败，保持在shell模式
      this.state.pendingModeSwitch = null;
      this.state.pendingModeData = {};
      this.state.outputBuffer = '';
      return;
    }
  }

  // 成功启动检测
  const successPatterns: Record<EditorMode, RegExp[]> = {
    gdb: [/\(gdb\)\s*$/, /GNU gdb/i],
    python: [/>>>\s*$/, /Python \d+\.\d+/i],
    mysql: [/mysql>\s*$/, /MariaDB \[.*\]>/],
    // 更多...
  };

  const pendingMode = this.state.pendingModeSwitch;
  if (pendingMode && successPatterns[pendingMode]) {
    for (const pattern of successPatterns[pendingMode]) {
      if (pattern.test(output)) {
        // 确认模式切换
        this.state.mode = pendingMode;
        // 生成语义事件...
      }
    }
  }
}
```

### 3.2 前端组件集成

#### 3.2.1 Docker终端集成 (`EnhancedGuacamoleTerminal.tsx`)

```typescript
// 初始化语义分析器
if (!semanticAnalyzerRef.current) {
  semanticAnalyzerRef.current = new TerminalSemanticAnalyzer((event: SemanticEvent) => {
    telemetryClient.trackSemanticEvent({
      action: event.action,
      intent: event.intent,
      description: event.description,
      category: event.category,
      details: event.details,
    });
  });
}

// 处理用户输入
term.onData((data: string) => {
  semanticAnalyzerRef.current.processInput(data);
});

// 处理终端输出（用于模式检测）
ws.onmessage = async (event: MessageEvent) => {
  if (event.data instanceof ArrayBuffer) {
    const text = decoder.decode(event.data);
    terminalRef.current.write(text);
    semanticAnalyzerRef.current.processOutput(text);
  }
};
```

#### 3.2.2 LXC终端集成 (`GuacamoleTerminal.tsx`)

由于Guacamole使用图形协议，需要将X11 keysym转换为字符：

```typescript
// Keysym到字符转换
const keysymToChar = useCallback((keysym: number): string | null => {
  // ASCII可打印字符 (keysym与Unicode相同)
  if (keysym >= 0x20 && keysym <= 0x7E) {
    return String.fromCharCode(keysym);
  }
  // 特殊键
  switch (keysym) {
    case 0xFF0D: return '\r'; // Enter
    case 0xFF08: return '\x7f'; // Backspace
    case 0xFF09: return '\t'; // Tab
    case 0xFF1B: return '\x1b'; // Escape
    case 0xFFE1: // Shift
    case 0xFFE3: // Control
    case 0xFFE9: // Alt
      return null; // 修饰键忽略
    default:
      return null;
  }
}, []);

// 键盘事件处理
keyboard.onkeydown = (keysym: number) => {
  client.sendKeyEvent(1, keysym);

  // 语义分析
  const char = keysymToChar(keysym);
  if (char !== null) {
    semanticAnalyzerRef.current.processInput(char);
  }
};
```

### 3.3 遥测数据客户端 (`telemetry.ts`)

#### 3.3.1 事件发送机制

```typescript
trackSemanticEvent(event: {
  action: string;
  intent: string;
  description: string;
  category: string;
  details: Record<string, unknown>;
}) {
  if (!this.user) return;
  this.sendEvents([
    {
      event_type: 'semantic',
      action: event.action,
      details: {
        intent: event.intent,
        description: event.description,
        category: event.category,
        ...event.details,
        timestamp: Date.now(),
      },
    },
  ]);
}
```

#### 3.3.2 数据负载结构

```json
{
  "actor": {
    "user_id": "student123",
    "course_id": "cs101",
    "lab_id": "lab-05",
    "container_id": "",
    "template_version": ""
  },
  "session": {
    "session_id": "uuid-v4",
    "user_agent": "Mozilla/5.0...",
    "started_at": "2025-11-18T10:00:00Z"
  },
  "events": [
    {
      "ts": "2025-11-18T10:05:32Z",
      "event_type": "semantic",
      "action": "command_executed",
      "severity": "info",
      "details": {
        "intent": "list_directory",
        "description": "Student listed all files including hidden files",
        "category": "file_system",
        "original_command": "ls -la",
        "flags": ["-l", "-a"],
        "arguments": [],
        "timestamp": 1731927932000
      }
    }
  ]
}
```

### 3.4 仪表板UI (`telemetry/index.tsx`)

#### 3.4.1 过滤功能

```typescript
// 过滤状态
const [behaviorFilterTypes, setBehaviorFilterTypes] = useState<string[]>([]);
const [behaviorFilterActions, setBehaviorFilterActions] = useState<string[]>([]);

// 过滤逻辑
{behaviorEvents
  .filter((event) => {
    const typeMatch = behaviorFilterTypes.length === 0 || behaviorFilterTypes.includes(event.event_type);
    const actionMatch = behaviorFilterActions.length === 0 || behaviorFilterActions.includes(event.action);
    return typeMatch && actionMatch;
  })
  .map((event) => (/* 渲染事件 */))}
```

**过滤选项**：
- **按事件类型**：terminal, semantic, editor, preview, workspace, lab, ui
- **按动作标签**：command_executed, enter_vim, gdb_command, page_view等
- **显示计数**：每个过滤选项显示对应事件数量
- **过滤摘要**："显示 X / Y 个事件"

#### 3.4.2 语义事件展示

语义事件使用特殊的紫色渐变卡片突出显示：

```tsx
{event.event_type === 'semantic' && 'description' in details && (
  <div className="rounded-lg border-2 border-purple-200 bg-gradient-to-r from-purple-50 to-indigo-50 p-3">
    <div className="flex items-center gap-2">
      <span className="text-lg">🧠</span>
      <span className="font-semibold text-purple-800">Semantic Analysis</span>
    </div>
    <div className="mt-2 text-base font-medium text-slate-800">
      {String(details.description)}
    </div>
    <div className="mt-2 flex flex-wrap gap-2">
      <span className="rounded-full bg-purple-100 px-3 py-1 text-xs font-medium text-purple-700">
        Intent: {String(details.intent)}
      </span>
      <span className="rounded-full bg-indigo-100 px-3 py-1 text-xs font-medium text-indigo-700">
        Category: {String(details.category)}
      </span>
    </div>
    {/* 编辑器会话详情 */}
    {'editor' in details && (
      <div className="mt-2 rounded bg-white/60 p-2 text-xs">
        <div><span className="font-semibold">Editor:</span> {String(details.editor)}</div>
        <div className="text-green-600">+{String(details.additions)} lines added</div>
        <div className="text-red-600">-{String(details.deletions)} lines deleted</div>
      </div>
    )}
  </div>
)}
```

## 4. 生成的语义事件示例

### 4.1 Shell命令执行

**输入**: `ls -la /home/student`

**生成事件**:
```json
{
  "event_type": "semantic",
  "action": "command_executed",
  "details": {
    "intent": "list_directory",
    "description": "Student listed all files including hidden files in /home/student",
    "category": "file_system",
    "original_command": "ls -la /home/student",
    "flags": ["-l", "-a"],
    "arguments": ["/home/student"],
    "risk_level": "safe"
  }
}
```

### 4.2 Git操作

**输入**: `git commit -m "fix bug in parser"`

**生成事件**:
```json
{
  "event_type": "semantic",
  "action": "git_operation",
  "details": {
    "intent": "version_control",
    "description": "Student committed changes with message: fix bug in parser",
    "category": "git",
    "operation": "commit",
    "message": "fix bug in parser"
  }
}
```

### 4.3 Vim编辑会话

**输入**: `vim main.c` → 编辑 → `:wq`

**生成事件**:
```json
{
  "event_type": "semantic",
  "action": "editor_session_end",
  "details": {
    "intent": "code_modification",
    "description": "Student edited main.c using vim, added 15 lines, deleted 3 lines",
    "category": "editor",
    "editor": "vim",
    "file_edited": "main.c",
    "additions": 15,
    "deletions": 3,
    "session_duration": 120000,
    "commands_used": ["w", "dd", "yy"]
  }
}
```

### 4.4 GDB调试会话

**输入**: `gdb ./program` → `break main` → `run`

**生成事件**:
```json
{
  "event_type": "semantic",
  "action": "enter_gdb",
  "details": {
    "intent": "debug_program",
    "description": "Student entered GDB debugger to debug ./program",
    "category": "debugging",
    "program": "./program"
  }
}

{
  "event_type": "semantic",
  "action": "gdb_command",
  "details": {
    "intent": "set_breakpoint",
    "description": "Student set breakpoint at main",
    "category": "debugging",
    "command": "break main",
    "target": "main"
  }
}
```

### 4.5 危险操作警告

**输入**: `sudo rm -rf /`

**生成事件**:
```json
{
  "event_type": "semantic",
  "action": "command_executed",
  "details": {
    "intent": "remove_file",
    "description": "Student executed dangerous recursive force delete operation with elevated privileges",
    "category": "file_system",
    "risk_level": "dangerous",
    "flags": ["-r", "-f"],
    "arguments": ["/"],
    "elevated": true
  }
}
```

## 5. 技术特性

### 5.1 性能优化

- **增量解析**：每次只处理新的输入字符，无需重新分析整个缓冲区
- **延迟模式切换**：通过输出检测避免不必要的状态变更
- **内存高效**：只保留必要的状态信息，定期清理缓冲区
- **批量事件发送**：支持批量发送事件以减少网络开销

### 5.2 可扩展性

- **模块化设计**：新命令只需添加到 `COMMAND_INTENTS` 字典
- **可插拔状态机**：新工具模式可以通过添加模式处理函数扩展
- **配置化描述**：语义描述模板支持自定义
- **事件类型扩展**：支持添加新的事件类型和动作

### 5.3 错误处理

- **优雅降级**：当分析失败时，仍然记录原始命令
- **未知命令处理**：对未识别的命令生成通用语义事件
- **模式恢复**：当工具意外退出时，自动恢复到shell模式
- **TypeScript类型安全**：完整的类型定义确保编译时检查

## 6. 部署配置

### 6.1 环境变量

```bash
# 前端配置
NEXT_PUBLIC_TELEMETRY_URL=http://telemetry-server:8090
NEXT_PUBLIC_TELEMETRY_API_KEY=your-api-key
NEXT_PUBLIC_GUAC_URL=https://guac.wolfctf.com/guacamole

# 后端配置
GUAC_BASE=https://guac.wolfctf.com/guacamole
GUAC_DATASOURCE=mysql
```

### 6.2 依赖安装

```bash
cd frontend
npm install shell-quote @types/shell-quote
```

### 6.3 Docker部署

```bash
# 重新构建前端
docker-compose build --no-cache frontend

# 启动服务
docker-compose up -d
```

## 7. 局限性与未来改进

### 7.1 当前局限

1. **Guacamole输出检测**：由于使用图形协议，无法解析LXC终端的输出
2. **复杂管道命令**：多级管道（如 `cat file | grep pattern | sort | uniq`）只分析第一个命令
3. **别名支持**：用户自定义别名无法自动识别
4. **国际化**：语义描述目前仅支持英文

### 7.2 未来改进方向

1. **机器学习增强**：
   - 使用NLP模型进行意图分类
   - 基于历史数据预测学生行为模式
   - 自动识别学习困难点

2. **更多工具支持**：
   - Emacs编辑器
   - LLDB调试器
   - Docker/kubectl命令
   - 更多REPL环境

3. **高级分析功能**：
   - 代码质量评分
   - 调试效率分析
   - 学习路径可视化
   - 实时协作监控

4. **实时告警**：
   - 危险操作即时通知
   - 学生卡住检测
   - 进度落后预警

5. **API增强**：
   - GraphQL查询支持
   - 实时WebSocket推送
   - 批量数据导出

## 8. 总结

Student Behavior Timeline子系统通过语义分析技术，成功地将低级别的终端输入转换为高层次的行为理解。该系统为教师提供了前所未有的洞察力，使他们能够：

- **实时监控**学生在实验室中的活动
- **理解学生意图**，而不仅仅是看到输入了什么
- **识别学习模式**和潜在问题
- **提供针对性指导**基于具体的行为数据

该系统的模块化设计使其易于扩展和维护，而其与现有遥测基础设施的无缝集成确保了数据的可靠收集和存储。随着更多功能的添加和机器学习技术的引入，这个子系统将成为教育技术中行为分析的强大工具。

---

**开发团队**: Claude Code
**最后更新**: 2025年11月18日
**版本**: 1.0.0
**Git提交历史**:
- `a94db96`: 初始语义事件UI显示
- `f59b81e`: 扩展命令支持（80→180+命令）
- `9e50b67`: 添加vim/gdb内部命令分析
- `49519d3`: 实现待定模式切换机制
- `00a4c9b`: 添加过滤功能
- `0ce78f6`: Guacamole LXC终端语义分析支持
- `6b2229f`: 可配置Guacamole URL
