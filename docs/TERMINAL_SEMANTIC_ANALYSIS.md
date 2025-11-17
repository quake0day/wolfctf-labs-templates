# Terminal Semantic Analysis Architecture

## Problem Statement

Transform raw terminal keystrokes into meaningful semantic events:
- `l`, `s`, `Enter` → "Student executed 'ls' command to list directory"
- Vim keystrokes → "Student edited file.py, added 5 lines, deleted 2 lines"

## Architecture Overview

```
Raw Input Stream → Input Buffer → Command Recognizer → Semantic Analyzer → Event Generator
                                         ↓
                               Context Manager (Shell/Vim/etc)
```

## Layer 1: Input Buffering & Command Recognition

### Approach: Stream-based Line Reconstruction

```typescript
class TerminalInputAnalyzer {
  private buffer: string = '';
  private mode: 'shell' | 'vim' | 'nano' | 'less' | 'other' = 'shell';
  private commandHistory: string[] = [];

  // Detect when Enter is pressed (command submitted)
  onInput(data: string): SemanticEvent[] {
    const events: SemanticEvent[] = [];

    for (const char of data) {
      if (char === '\r' || char === '\n') {
        // Command submitted
        if (this.mode === 'shell' && this.buffer.trim()) {
          events.push(this.analyzeShellCommand(this.buffer));
        }
        this.buffer = '';
      } else if (char === '\x7f' || char === '\b') {
        // Backspace
        this.buffer = this.buffer.slice(0, -1);
      } else if (char === '\x1b') {
        // Escape sequence (handle arrow keys, etc.)
        // ...
      } else {
        this.buffer += char;
      }
    }

    return events;
  }
}
```

## Layer 2: Shell Command Semantic Analysis

### Using bashlex (Python) or shell-quote (Node.js)

```typescript
interface CommandSemantics {
  command: string;
  intent: string;
  category: 'file_system' | 'process' | 'network' | 'git' | 'editor' | 'build' | 'other';
  targets?: string[];
  flags?: string[];
  risk_level: 'safe' | 'moderate' | 'dangerous';
}

const COMMAND_INTENTS: Record<string, CommandSemantics> = {
  'ls': { intent: 'list_directory', category: 'file_system', risk_level: 'safe' },
  'cd': { intent: 'change_directory', category: 'file_system', risk_level: 'safe' },
  'cat': { intent: 'view_file_content', category: 'file_system', risk_level: 'safe' },
  'rm': { intent: 'delete_file', category: 'file_system', risk_level: 'dangerous' },
  'vim': { intent: 'edit_file', category: 'editor', risk_level: 'safe' },
  'nano': { intent: 'edit_file', category: 'editor', risk_level: 'safe' },
  'git': { intent: 'version_control', category: 'git', risk_level: 'moderate' },
  'make': { intent: 'build_project', category: 'build', risk_level: 'moderate' },
  'gcc': { intent: 'compile_code', category: 'build', risk_level: 'safe' },
  'python': { intent: 'run_python', category: 'process', risk_level: 'moderate' },
  'node': { intent: 'run_node', category: 'process', risk_level: 'moderate' },
  'npm': { intent: 'package_management', category: 'build', risk_level: 'moderate' },
  'curl': { intent: 'http_request', category: 'network', risk_level: 'moderate' },
  'wget': { intent: 'download_file', category: 'network', risk_level: 'moderate' },
  'sudo': { intent: 'elevated_privileges', category: 'process', risk_level: 'dangerous' },
};
```

## Layer 3: Editor Mode Detection & Tracking

### Vim/Nano Session Tracking

```typescript
class EditorSessionTracker {
  private editorType: 'vim' | 'nano' | 'emacs' | null = null;
  private filePath: string = '';
  private changes: { additions: number; deletions: number } = { additions: 0, deletions: 0 };
  private vimMode: 'normal' | 'insert' | 'visual' | 'command' = 'normal';

  detectEditorStart(command: string): void {
    if (command.startsWith('vim ') || command.startsWith('vi ')) {
      this.editorType = 'vim';
      this.filePath = command.split(' ')[1];
    } else if (command.startsWith('nano ')) {
      this.editorType = 'nano';
      this.filePath = command.split(' ')[1];
    }
  }

  // Track Vim keystrokes
  onVimInput(key: string): void {
    if (this.vimMode === 'normal') {
      if (key === 'i' || key === 'a' || key === 'o') {
        this.vimMode = 'insert';
      } else if (key === ':') {
        this.vimMode = 'command';
      }
    } else if (this.vimMode === 'insert') {
      if (key === '\x1b') { // ESC
        this.vimMode = 'normal';
      } else if (key === '\r' || key === '\n') {
        this.changes.additions++;
      } else if (key === '\x7f') { // Backspace in insert mode
        // Track deletions
      }
    }
  }

  onEditorExit(): SemanticEvent {
    return {
      type: 'editor_session',
      editor: this.editorType,
      file: this.filePath,
      changes: this.changes,
    };
  }
}
```

## Layer 4: Semantic Event Generation

```typescript
interface SemanticEvent {
  timestamp: number;
  event_type: string;
  action: string;
  intent: string;
  description: string;
  details: Record<string, unknown>;
  context: {
    working_directory?: string;
    user_id: string;
    lab_id: string;
    session_id: string;
  };
}

// Example Generated Events:
{
  timestamp: 1700000000,
  event_type: 'terminal',
  action: 'command_executed',
  intent: 'list_directory',
  description: 'Student listed files in current directory',
  details: {
    command: 'ls -la',
    flags: ['-l', '-a'],
    working_directory: '/home/student/lab1',
  }
}

{
  timestamp: 1700000010,
  event_type: 'editor',
  action: 'file_edited',
  intent: 'code_modification',
  description: 'Student edited main.c using vim, added 12 lines, deleted 3 lines',
  details: {
    editor: 'vim',
    file_path: 'main.c',
    additions: 12,
    deletions: 3,
    session_duration_seconds: 45,
  }
}
```

## Recommended Libraries

### JavaScript/TypeScript (Frontend)

1. **shell-quote** - Parse shell commands
   ```bash
   npm install shell-quote
   ```

2. **ansi-parser** - Parse ANSI escape sequences
   ```bash
   npm install ansi-parser
   ```

3. **xterm-addon-serialize** - Serialize terminal state
   ```bash
   npm install xterm-addon-serialize
   ```

### Python (Backend Processing)

1. **bashlex** - Parse bash syntax
   ```bash
   pip install bashlex
   ```

2. **pyte** - VTXXX terminal emulator in Python
   ```bash
   pip install pyte
   ```

3. **TermRecord** - Record terminal sessions
   ```bash
   pip install TermRecord
   ```

### Go (Backend)

1. **go-shellquote** - Shell quoting/unquoting
   ```bash
   go get github.com/kballard/go-shellquote
   ```

2. **tcell** - Terminal handling
   ```bash
   go get github.com/gdamore/tcell/v2
   ```

## Implementation Strategy

### Option A: Client-Side Processing (Recommended for real-time)

```typescript
// In xterm.js terminal component
terminal.onData((data) => {
  const analyzer = new TerminalSemanticAnalyzer();
  const events = analyzer.processInput(data);

  for (const event of events) {
    telemetryClient.trackSemanticEvent(event);
  }
});
```

**Pros:**
- Real-time analysis
- Low server load
- Can capture user intent immediately

**Cons:**
- More complex client-side code
- Can't see actual command output

### Option B: Server-Side Processing (Recommended for accuracy)

Process raw telemetry events in batches:

```go
// Backend service
func AnalyzeTerminalSession(events []TelemetryEvent) []SemanticEvent {
    analyzer := NewTerminalAnalyzer()

    for _, event := range events {
        if event.EventType == "terminal" && event.Action == "input" {
            analyzer.ProcessInput(event.Details["input"].(string))
        }
    }

    return analyzer.GetSemanticEvents()
}
```

**Pros:**
- More accurate (can see input + output)
- Simpler client code
- Can use ML models

**Cons:**
- Delayed analysis
- Higher server load

### Option C: Hybrid Approach (Best of both)

1. Client captures raw input + output
2. Client does simple pattern matching (command detection)
3. Server does deep semantic analysis
4. Server can use ML to classify intent

## ML-Based Intent Classification

For advanced semantic understanding, consider:

1. **Command Classification Model**
   - Train on common shell commands
   - Classify intent (debugging, building, exploring, etc.)

2. **Sequence Pattern Recognition**
   - Detect patterns like: `ls` → `cd dir` → `vim file` = "Navigating to edit file"

3. **User Behavior Clustering**
   - Group similar student behaviors
   - Identify struggling vs proficient students

### Example with Hugging Face Transformers

```python
from transformers import pipeline

classifier = pipeline("text-classification", model="your-trained-model")

def classify_command_intent(command: str) -> str:
    result = classifier(f"Linux command: {command}")
    return result[0]['label']  # e.g., "FILE_EXPLORATION", "CODE_EDITING", etc.
```

## Practical Implementation Steps

### Step 1: Enhanced Input Capture

Modify xterm.js integration to capture both input and output:

```typescript
// Track command and its output together
terminal.onData((inputData) => {
  inputBuffer += inputData;

  if (inputData.includes('\r') || inputData.includes('\n')) {
    const command = extractCommand(inputBuffer);
    if (command) {
      currentCommandId = generateId();
      telemetryClient.trackCommandStart(command, currentCommandId);
    }
  }
});

terminal.onRender((renderData) => {
  // Capture output after command
  if (currentCommandId) {
    telemetryClient.trackCommandOutput(currentCommandId, renderData);
  }
});
```

### Step 2: Command Pattern Matching

```typescript
const COMMAND_PATTERNS = {
  file_listing: /^(ls|dir|tree)\s*/,
  directory_change: /^cd\s+(.+)/,
  file_view: /^(cat|less|more|head|tail)\s+(.+)/,
  file_edit: /^(vim?|nano|emacs|code)\s+(.+)/,
  file_create: /^(touch|mkdir)\s+(.+)/,
  file_delete: /^(rm|rmdir)\s+(.+)/,
  git_operation: /^git\s+(\w+)/,
  compilation: /^(gcc|g\+\+|make|cmake|cargo|rustc)\s*/,
  execution: /^(\.\/.+|python|node|java|ruby)\s*/,
  package_management: /^(npm|pip|apt|yum|brew)\s+/,
};

function categorizeCommand(command: string): CommandCategory {
  for (const [category, pattern] of Object.entries(COMMAND_PATTERNS)) {
    if (pattern.test(command)) {
      return category as CommandCategory;
    }
  }
  return 'other';
}
```

### Step 3: Session Context Tracking

```typescript
class SessionContext {
  workingDirectory: string = '~';
  openFiles: string[] = [];
  currentEditor: string | null = null;
  gitBranch: string = 'main';

  updateFromCommand(command: string, output: string) {
    if (command.startsWith('cd ')) {
      this.workingDirectory = this.resolvePath(command.slice(3));
    } else if (command.startsWith('pwd')) {
      this.workingDirectory = output.trim();
    } else if (command.match(/^(vim?|nano)\s+/)) {
      this.currentEditor = command.split(' ')[0];
      this.openFiles.push(command.split(' ')[1]);
    } else if (command.startsWith('git checkout ')) {
      this.gitBranch = command.split(' ')[2];
    }
  }
}
```

## Summary

**Recommended Approach:**
1. Use **shell-quote** for parsing shell commands
2. Implement **state machine** for editor mode detection
3. Build **command intent classifier** (pattern-based first, ML later)
4. Track **session context** (cwd, open files, git branch)
5. Generate **semantic events** with human-readable descriptions

**Key Libraries:**
- Frontend: shell-quote, xterm-addon-serialize
- Backend (Python): bashlex, pyte
- Backend (Go): go-shellquote

This architecture will transform:
- `ls -la` → "Student listed all files including hidden files"
- `vim main.c` + editing → "Student edited main.c, added 10 lines of code"
- `git add . && git commit -m "fix bug"` → "Student committed changes with message 'fix bug'"
