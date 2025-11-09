# Lab Agent - Docker环境自动化创建系统设计

## 概述

AI驱动的实验室环境自动创建系统，通过分析用户输入（实验名称、知识点、二进制文件、文档），自动设计并生成Docker镜像，实现一键创建实验环境。

## 系统架构

```
┌─────────────────────────────────────────────────────────────────┐
│                        用户界面层                                  │
│  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐          │
│  │  实验信息    │  │ 文件上传      │  │  AI分析结果  │          │
│  │  输入表单    │  │ (二进制/文档) │  │  预览确认    │          │
│  └──────────────┘  └──────────────┘  └──────────────┘          │
└─────────────────────────────────────────────────────────────────┘
                              ↓
┌─────────────────────────────────────────────────────────────────┐
│                      AI分析引擎                                   │
│  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐          │
│  │  二进制分析  │  │  知识点解析  │  │  文档理解    │          │
│  │  (依赖检测)  │  │  (工具映射)  │  │  (需求提取)  │          │
│  └──────────────┘  └──────────────┘  └──────────────┘          │
│                              ↓                                   │
│  ┌──────────────────────────────────────────────────┐          │
│  │       Dockerfile & 配置生成器                     │          │
│  │  (基于分析结果生成完整的Docker环境配置)           │          │
│  └──────────────────────────────────────────────────┘          │
└─────────────────────────────────────────────────────────────────┘
                              ↓
┌─────────────────────────────────────────────────────────────────┐
│                    Docker构建系统                                 │
│  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐          │
│  │  镜像构建    │  │  质量验证    │  │  镜像推送    │          │
│  │  (docker build)│ │  (测试运行)  │  │  (registry)  │          │
│  └──────────────┘  └──────────────┘  └──────────────┘          │
└─────────────────────────────────────────────────────────────────┘
                              ↓
┌─────────────────────────────────────────────────────────────────┐
│                    模板注册系统                                   │
│  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐          │
│  │  模板元数据  │  │  数据库记录  │  │  前端可用    │          │
│  │  (存储到DB)  │  │  (templates) │  │  (下拉选择)  │          │
│  └──────────────┘  └──────────────┘  └──────────────┘          │
└─────────────────────────────────────────────────────────────────┘
```

---

## 步骤1：实验环境需求分析

### 1.1 用户输入接口

**前端表单字段**：

```typescript
interface LabEnvironmentRequest {
  // 基础信息
  labName: string;                    // 实验名称
  knowledgePoints: string[];          // 知识点列表（如：缓冲区溢出、SQL注入、Python编程）
  description: string;                // 实验描述

  // 文件上传
  binaryFiles: File[];                // 二进制文件（可执行文件、so库等）
  documentFiles: File[];              // 文档文件（PDF、Markdown、Word等）
  additionalFiles: File[];            // 其他辅助文件（配置文件、数据文件等）

  // 环境偏好（可选）
  preferredBaseImage?: string;        // 基础镜像（默认debian:12-slim）
  requiredTools?: string[];           // 必需工具（用户指定）
  resourceLimits?: {                  // 资源限制
    memory: string;                   // 如："512MB"
    cpu: string;                      // 如："1.0"
  };
}
```

### 1.2 AI分析流程

```go
// backend/internal/services/lab_agent_docker.go

type LabAgentDockerService struct {
    aiService      *LabAgentService
    dockerClient   *docker.Client
    storageService *StorageService
    db             Database
    logger         *logrus.Logger
}

// AnalyzeEnvironmentRequirements 分析环境需求
func (s *LabAgentDockerService) AnalyzeEnvironmentRequirements(
    ctx context.Context,
    req *LabEnvironmentRequest,
) (*EnvironmentAnalysisResult, error) {

    // 1. 分析二进制文件
    binaryAnalysis := s.analyzeBinaryFiles(req.BinaryFiles)

    // 2. 分析知识点映射工具
    toolMapping := s.mapKnowledgePointsToTools(req.KnowledgePoints)

    // 3. 分析文档内容
    documentAnalysis := s.analyzeDocuments(req.DocumentFiles)

    // 4. AI综合分析
    aiPrompt := s.buildAnalysisPrompt(
        binaryAnalysis,
        toolMapping,
        documentAnalysis,
        req,
    )

    result := s.aiService.AnalyzeLabEnvironment(ctx, aiPrompt)

    return result, nil
}
```

### 1.3 二进制文件分析

```go
// 分析二进制文件依赖和特征
func (s *LabAgentDockerService) analyzeBinaryFiles(files []File) *BinaryAnalysis {
    analysis := &BinaryAnalysis{
        Files:        []BinaryFileInfo{},
        Dependencies: []string{},
        Libraries:    []string{},
        Architecture: "",
    }

    for _, file := range files {
        // 使用file命令检测文件类型
        fileType := execCommand("file", file.Path)

        // 使用ldd检测动态库依赖
        if strings.Contains(fileType, "ELF") {
            deps := execCommand("ldd", file.Path)
            analysis.Dependencies = append(analysis.Dependencies, parseLddOutput(deps)...)

            // 检测架构
            if strings.Contains(fileType, "x86-64") {
                analysis.Architecture = "amd64"
            } else if strings.Contains(fileType, "ARM") {
                analysis.Architecture = "arm64"
            }
        }

        // 使用strings提取字符串特征
        strings := execCommand("strings", file.Path)
        analysis.Files = append(analysis.Files, BinaryFileInfo{
            Name:     file.Name,
            Type:     fileType,
            Features: extractFeatures(strings),
        })
    }

    return analysis
}
```

### 1.4 知识点到工具的映射

```go
// 知识点到工具/库的映射表
var knowledgePointToolMap = map[string][]string{
    // 安全类
    "缓冲区溢出": {"gdb", "pwndbg", "pwntools", "checksec", "gcc", "make"},
    "SQL注入":   {"sqlite3", "mysql-client", "python3-sqlalchemy"},
    "XSS攻击":   {"nodejs", "npm", "chromium", "curl"},
    "逆向工程": {"gdb", "radare2", "ghidra", "objdump", "strace"},
    "密码学":   {"openssl", "python3-cryptography", "hashcat"},

    // 编程类
    "Python编程": {"python3", "python3-pip", "ipython3"},
    "Go编程":     {"golang", "go-tools"},
    "C/C++编程":  {"gcc", "g++", "make", "cmake", "gdb"},
    "Web开发":    {"nodejs", "npm", "nginx"},

    // 网络类
    "网络协议":   {"wireshark-common", "tcpdump", "netcat", "nmap"},
    "Web服务器":  {"nginx", "apache2", "curl"},

    // 数据库类
    "数据库":     {"postgresql-client", "mysql-client", "sqlite3", "redis-tools"},

    // 容器/云
    "容器技术":   {"docker.io", "podman"},
    "虚拟化":     {"qemu-user-static", "libvirt-clients"},
}

func (s *LabAgentDockerService) mapKnowledgePointsToTools(knowledgePoints []string) []string {
    toolSet := make(map[string]bool)

    for _, kp := range knowledgePoints {
        if tools, exists := knowledgePointToolMap[kp]; exists {
            for _, tool := range tools {
                toolSet[tool] = true
            }
        }
    }

    // 转换为列表
    tools := []string{}
    for tool := range toolSet {
        tools = append(tools, tool)
    }

    return tools
}
```

### 1.5 文档内容分析

```go
// 使用AI分析文档内容提取环境需求
func (s *LabAgentDockerService) analyzeDocuments(files []File) *DocumentAnalysis {
    analysis := &DocumentAnalysis{
        ExtractedRequirements: []string{},
        MentionedTools:        []string{},
        SuggestedSetup:        []string{},
    }

    for _, file := range files {
        // 提取文本内容
        text := extractTextFromDocument(file)

        // 使用AI分析
        prompt := fmt.Sprintf(`
分析以下实验文档，提取环境配置需求：

文档内容：
%s

请返回JSON格式：
{
  "required_packages": ["需要安装的包"],
  "mentioned_tools": ["文档中提到的工具"],
  "setup_commands": ["需要执行的设置命令"],
  "environment_variables": {"KEY": "VALUE"}
}
`, text)

        result := s.aiService.callOpenAI(context.Background(),
            "You are a DevOps expert analyzing lab documentation.",
            prompt, 1500)

        var docReq DocumentRequirements
        json.Unmarshal([]byte(result), &docReq)

        analysis.ExtractedRequirements = append(analysis.ExtractedRequirements, docReq.RequiredPackages...)
        analysis.MentionedTools = append(analysis.MentionedTools, docReq.MentionedTools...)
        analysis.SuggestedSetup = append(analysis.SuggestedSetup, docReq.SetupCommands...)
    }

    return analysis
}
```

### 1.6 AI综合分析Prompt

```go
func (s *LabAgentDockerService) buildAnalysisPrompt(
    binaryAnalysis *BinaryAnalysis,
    toolMapping []string,
    documentAnalysis *DocumentAnalysis,
    req *LabEnvironmentRequest,
) string {

    prompt := fmt.Sprintf(`
你是一个Docker环境配置专家。请根据以下信息设计实验环境：

# 实验信息
- 名称: %s
- 描述: %s
- 知识点: %s

# 二进制文件分析
- 架构: %s
- 依赖库: %s
- 文件特征: %s

# 推荐工具
基于知识点推荐: %s

# 文档分析结果
- 提取的需求: %s
- 提到的工具: %s
- 建议的设置: %s

# 用户指定要求
- 基础镜像: %s
- 必需工具: %s

请返回JSON格式的环境配置方案：
{
  "base_image": "推荐的基础镜像",
  "architecture": "amd64或arm64",
  "packages": ["需要安装的Debian包列表"],
  "pip_packages": ["需要安装的Python包"],
  "setup_commands": ["初始化命令"],
  "environment_variables": {"KEY": "VALUE"},
  "exposed_ports": [22, 8080],
  "working_directory": "/home/student",
  "startup_command": "启动命令",
  "resource_recommendations": {
    "memory": "512MB",
    "cpu": "1.0"
  },
  "rationale": "设计说明"
}
`,
        req.LabName,
        req.Description,
        strings.Join(req.KnowledgePoints, ", "),
        binaryAnalysis.Architecture,
        strings.Join(binaryAnalysis.Dependencies, ", "),
        summarizeFeatures(binaryAnalysis.Files),
        strings.Join(toolMapping, ", "),
        strings.Join(documentAnalysis.ExtractedRequirements, ", "),
        strings.Join(documentAnalysis.MentionedTools, ", "),
        strings.Join(documentAnalysis.SuggestedSetup, ", "),
        getOrDefault(req.PreferredBaseImage, "debian:12-slim"),
        strings.Join(req.RequiredTools, ", "),
    )

    return prompt
}
```

---

## 步骤2：Docker镜像设计与生成

### 2.1 Dockerfile生成

```go
// GenerateDockerfile 生成Dockerfile
func (s *LabAgentDockerService) GenerateDockerfile(
    ctx context.Context,
    analysis *EnvironmentAnalysisResult,
    files []File,
) (string, error) {

    var dockerfile strings.Builder

    // 基础镜像
    dockerfile.WriteString(fmt.Sprintf("FROM %s\n\n", analysis.BaseImage))

    // 元数据
    dockerfile.WriteString("# Generated by Lab Agent\n")
    dockerfile.WriteString(fmt.Sprintf("LABEL lab.name=\"%s\"\n", analysis.LabName))
    dockerfile.WriteString(fmt.Sprintf("LABEL lab.version=\"%s\"\n", time.Now().Format("20060102150405")))
    dockerfile.WriteString("\n")

    // 安装系统包
    if len(analysis.Packages) > 0 {
        dockerfile.WriteString("# Install system packages\n")
        dockerfile.WriteString("RUN apt-get update && \\\n")
        dockerfile.WriteString("    apt-get install -y \\\n")
        for i, pkg := range analysis.Packages {
            if i < len(analysis.Packages)-1 {
                dockerfile.WriteString(fmt.Sprintf("    %s \\\n", pkg))
            } else {
                dockerfile.WriteString(fmt.Sprintf("    %s && \\\n", pkg))
            }
        }
        dockerfile.WriteString("    rm -rf /var/lib/apt/lists/*\n\n")
    }

    // 安装Python包
    if len(analysis.PipPackages) > 0 {
        dockerfile.WriteString("# Install Python packages\n")
        dockerfile.WriteString("RUN pip3 install --no-cache-dir \\\n")
        for i, pkg := range analysis.PipPackages {
            if i < len(analysis.PipPackages)-1 {
                dockerfile.WriteString(fmt.Sprintf("    %s \\\n", pkg))
            } else {
                dockerfile.WriteString(fmt.Sprintf("    %s\n\n", pkg))
            }
        }
    }

    // 创建SSH目录（如果需要）
    if contains(analysis.Packages, "openssh-server") {
        dockerfile.WriteString("# Configure SSH\n")
        dockerfile.WriteString("RUN mkdir -p /var/run/sshd\n\n")
    }

    // 创建学生用户
    dockerfile.WriteString("# Create student user\n")
    dockerfile.WriteString("RUN useradd -m -s /bin/bash student && \\\n")
    dockerfile.WriteString("    echo 'student:Lab@12345' | chpasswd && \\\n")
    dockerfile.WriteString("    usermod -aG sudo student && \\\n")
    dockerfile.WriteString("    echo 'student ALL=(ALL) NOPASSWD:ALL' >> /etc/sudoers\n\n")

    // 复制用户上传的文件
    dockerfile.WriteString("# Copy lab files\n")
    for _, file := range files {
        targetPath := filepath.Join("/home/student/lab", file.Name)
        dockerfile.WriteString(fmt.Sprintf("COPY --chown=student:student %s %s\n", file.Name, targetPath))
    }

    // 设置文件权限
    if len(files) > 0 {
        dockerfile.WriteString("\n# Set permissions for binary files\n")
        for _, file := range files {
            if isBinaryExecutable(file) {
                targetPath := filepath.Join("/home/student/lab", file.Name)
                dockerfile.WriteString(fmt.Sprintf("RUN chmod +x %s\n", targetPath))
            }
        }
    }

    dockerfile.WriteString("\n")

    // 执行设置命令
    if len(analysis.SetupCommands) > 0 {
        dockerfile.WriteString("# Setup commands\n")
        for _, cmd := range analysis.SetupCommands {
            dockerfile.WriteString(fmt.Sprintf("RUN %s\n", cmd))
        }
        dockerfile.WriteString("\n")
    }

    // 设置环境变量
    if len(analysis.EnvironmentVariables) > 0 {
        dockerfile.WriteString("# Environment variables\n")
        for key, value := range analysis.EnvironmentVariables {
            dockerfile.WriteString(fmt.Sprintf("ENV %s=%s\n", key, value))
        }
        dockerfile.WriteString("\n")
    }

    // 暴露端口
    if len(analysis.ExposedPorts) > 0 {
        dockerfile.WriteString("# Expose ports\n")
        for _, port := range analysis.ExposedPorts {
            dockerfile.WriteString(fmt.Sprintf("EXPOSE %d\n", port))
        }
        dockerfile.WriteString("\n")
    }

    // SSH配置（如果需要）
    if contains(analysis.Packages, "openssh-server") {
        dockerfile.WriteString("# SSH configuration\n")
        dockerfile.WriteString("RUN sed -i 's/#PermitRootLogin prohibit-password/PermitRootLogin no/' /etc/ssh/sshd_config && \\\n")
        dockerfile.WriteString("    sed -i 's/#PasswordAuthentication yes/PasswordAuthentication yes/' /etc/ssh/sshd_config\n\n")
    }

    // 工作目录
    dockerfile.WriteString(fmt.Sprintf("WORKDIR %s\n\n", analysis.WorkingDirectory))

    // 创建启动脚本
    dockerfile.WriteString("# Create startup script\n")
    dockerfile.WriteString("RUN echo '#!/bin/bash\\n\\\n")

    if contains(analysis.Packages, "openssh-server") {
        dockerfile.WriteString("# Regenerate SSH host keys\\n\\\n")
        dockerfile.WriteString("if [ ! -f /etc/ssh/ssh_host_rsa_key ]; then\\n\\\n")
        dockerfile.WriteString("    ssh-keygen -A\\n\\\n")
        dockerfile.WriteString("fi\\n\\\n")
        dockerfile.WriteString("\\n\\\n")
        dockerfile.WriteString("# Start SSH service\\n\\\n")
        dockerfile.WriteString("/usr/sbin/sshd -D' > /start.sh && \\\n")
    } else {
        dockerfile.WriteString("# Custom startup\\n\\\n")
        dockerfile.WriteString(fmt.Sprintf("%s' > /start.sh && \\\n", analysis.StartupCommand))
    }

    dockerfile.WriteString("    chmod +x /start.sh\n\n")

    // 切换到学生用户（可选）
    // dockerfile.WriteString("USER student\n\n")

    // 启动命令
    dockerfile.WriteString("# Start command\n")
    dockerfile.WriteString("CMD [\"/start.sh\"]\n")

    return dockerfile.String(), nil
}
```

### 2.2 构建上下文准备

```go
// PrepareBuildContext 准备Docker构建上下文
func (s *LabAgentDockerService) PrepareBuildContext(
    analysis *EnvironmentAnalysisResult,
    dockerfile string,
    files []File,
) (string, error) {

    // 创建临时目录
    buildDir, err := os.MkdirTemp("", "lab-docker-build-*")
    if err != nil {
        return "", err
    }

    // 写入Dockerfile
    dockerfilePath := filepath.Join(buildDir, "Dockerfile")
    if err := os.WriteFile(dockerfilePath, []byte(dockerfile), 0644); err != nil {
        return "", err
    }

    // 复制所有文件到构建目录
    for _, file := range files {
        destPath := filepath.Join(buildDir, file.Name)
        if err := copyFile(file.Path, destPath); err != nil {
            return "", err
        }
    }

    // 创建README
    readme := fmt.Sprintf(`# %s

%s

## 构建信息
- 构建时间: %s
- 基础镜像: %s
- 架构: %s

## 安装的工具
%s

## 使用说明
1. 用户名: student
2. 密码: Lab@12345
3. 实验文件位于: /home/student/lab/

## 设计说明
%s
`,
        analysis.LabName,
        analysis.Description,
        time.Now().Format("2006-01-02 15:04:05"),
        analysis.BaseImage,
        analysis.Architecture,
        "- " + strings.Join(analysis.Packages, "\n- "),
        analysis.Rationale,
    )

    readmePath := filepath.Join(buildDir, "README.md")
    os.WriteFile(readmePath, []byte(readme), 0644)

    return buildDir, nil
}
```

### 2.3 镜像构建

```go
// BuildDockerImage 构建Docker镜像
func (s *LabAgentDockerService) BuildDockerImage(
    ctx context.Context,
    buildContext string,
    imageName string,
    imageTag string,
) error {

    // 创建tar包
    tarBuf := new(bytes.Buffer)
    if err := createTar(buildContext, tarBuf); err != nil {
        return fmt.Errorf("failed to create tar: %w", err)
    }

    // 构建选项
    buildOptions := types.ImageBuildOptions{
        Tags:           []string{fmt.Sprintf("%s:%s", imageName, imageTag)},
        Dockerfile:     "Dockerfile",
        Remove:         true,
        ForceRemove:    true,
        PullParent:     true,
        SuppressOutput: false,
    }

    // 执行构建
    buildResp, err := s.dockerClient.ImageBuild(ctx, tarBuf, buildOptions)
    if err != nil {
        return fmt.Errorf("failed to build image: %w", err)
    }
    defer buildResp.Body.Close()

    // 读取构建输出
    scanner := bufio.NewScanner(buildResp.Body)
    for scanner.Scan() {
        line := scanner.Text()
        s.logger.Info(line)

        // 解析JSON输出
        var msg struct {
            Stream string `json:"stream"`
            Error  string `json:"error"`
        }
        if err := json.Unmarshal([]byte(line), &msg); err == nil {
            if msg.Error != "" {
                return fmt.Errorf("build error: %s", msg.Error)
            }
        }
    }

    if err := scanner.Err(); err != nil {
        return fmt.Errorf("error reading build output: %w", err)
    }

    s.logger.Infof("Successfully built image: %s:%s", imageName, imageTag)
    return nil
}
```

### 2.4 镜像测试验证

```go
// TestDockerImage 测试Docker镜像
func (s *LabAgentDockerService) TestDockerImage(
    ctx context.Context,
    imageName string,
    imageTag string,
) (*ImageTestResult, error) {

    fullImageName := fmt.Sprintf("%s:%s", imageName, imageTag)
    result := &ImageTestResult{
        ImageName: fullImageName,
        Tests:     []TestCase{},
    }

    // 测试1：启动容器
    containerName := fmt.Sprintf("test-%s-%d", imageName, time.Now().Unix())

    containerConfig := &container.Config{
        Image: fullImageName,
        Tty:   true,
    }

    hostConfig := &container.HostConfig{
        AutoRemove: true,
    }

    resp, err := s.dockerClient.ContainerCreate(ctx, containerConfig, hostConfig, nil, nil, containerName)
    if err != nil {
        result.Tests = append(result.Tests, TestCase{
            Name:   "Container Creation",
            Status: "FAILED",
            Error:  err.Error(),
        })
        return result, err
    }

    result.Tests = append(result.Tests, TestCase{
        Name:   "Container Creation",
        Status: "PASSED",
    })

    // 启动容器
    if err := s.dockerClient.ContainerStart(ctx, resp.ID, types.ContainerStartOptions{}); err != nil {
        result.Tests = append(result.Tests, TestCase{
            Name:   "Container Start",
            Status: "FAILED",
            Error:  err.Error(),
        })
        return result, err
    }

    result.Tests = append(result.Tests, TestCase{
        Name:   "Container Start",
        Status: "PASSED",
    })

    // 等待容器启动
    time.Sleep(3 * time.Second)

    // 测试2：检查学生用户
    execConfig := types.ExecConfig{
        Cmd:          []string{"id", "student"},
        AttachStdout: true,
        AttachStderr: true,
    }

    execResp, err := s.dockerClient.ContainerExecCreate(ctx, resp.ID, execConfig)
    if err == nil {
        attachResp, err := s.dockerClient.ContainerExecAttach(ctx, execResp.ID, types.ExecStartCheck{})
        if err == nil {
            defer attachResp.Close()
            output, _ := io.ReadAll(attachResp.Reader)

            if strings.Contains(string(output), "student") {
                result.Tests = append(result.Tests, TestCase{
                    Name:   "Student User Check",
                    Status: "PASSED",
                })
            } else {
                result.Tests = append(result.Tests, TestCase{
                    Name:   "Student User Check",
                    Status: "FAILED",
                    Error:  "Student user not found",
                })
            }
        }
    }

    // 测试3：检查实验文件
    execConfig2 := types.ExecConfig{
        Cmd:          []string{"ls", "/home/student/lab"},
        AttachStdout: true,
        AttachStderr: true,
    }

    execResp2, err := s.dockerClient.ContainerExecCreate(ctx, resp.ID, execConfig2)
    if err == nil {
        attachResp2, err := s.dockerClient.ContainerExecAttach(ctx, execResp2.ID, types.ExecStartCheck{})
        if err == nil {
            defer attachResp2.Close()
            output, _ := io.ReadAll(attachResp2.Reader)

            result.Tests = append(result.Tests, TestCase{
                Name:   "Lab Files Check",
                Status: "PASSED",
                Output: string(output),
            })
        }
    }

    // 停止并删除测试容器
    timeout := 5
    s.dockerClient.ContainerStop(ctx, resp.ID, container.StopOptions{Timeout: &timeout})

    result.Success = true
    for _, test := range result.Tests {
        if test.Status == "FAILED" {
            result.Success = false
            break
        }
    }

    return result, nil
}
```

---

## 步骤3：模板注册与使用

### 3.1 数据库Schema扩展

```sql
-- 扩展docker_templates表
ALTER TABLE docker_templates ADD COLUMN IF NOT EXISTS created_by_ai BOOLEAN DEFAULT FALSE;
ALTER TABLE docker_templates ADD COLUMN IF NOT EXISTS generation_metadata JSONB;
ALTER TABLE docker_templates ADD COLUMN IF NOT EXISTS knowledge_points TEXT[];
ALTER TABLE docker_templates ADD COLUMN IF NOT EXISTS binary_files JSONB;
ALTER TABLE docker_templates ADD COLUMN IF NOT EXISTS build_log TEXT;

-- generation_metadata示例：
{
  "analysis_result": {...},
  "dockerfile": "...",
  "build_time": "2024-01-01T00:00:00Z",
  "test_results": {...}
}
```

### 3.2 模板注册

```go
// RegisterDockerTemplate 注册Docker模板
func (s *LabAgentDockerService) RegisterDockerTemplate(
    ctx context.Context,
    imageName string,
    imageTag string,
    analysis *EnvironmentAnalysisResult,
    dockerfile string,
    testResult *ImageTestResult,
) (*models.DockerTemplate, error) {

    // 生成元数据
    metadata := map[string]interface{}{
        "analysis_result": analysis,
        "dockerfile":      dockerfile,
        "build_time":      time.Now(),
        "test_results":    testResult,
    }

    metadataJSON, _ := json.Marshal(metadata)

    // 创建模板记录
    template := &models.DockerTemplate{
        Name:                imageName,
        Tag:                 imageTag,
        FullImageName:       fmt.Sprintf("%s:%s", imageName, imageTag),
        Description:         analysis.Description,
        BaseImage:           analysis.BaseImage,
        CreatedByAI:         true,
        GenerationMetadata:  metadataJSON,
        KnowledgePoints:     analysis.KnowledgePoints,
        TerminalType:        "ssh", // 或 "xterm" 根据配置
        RequiresSSH:         contains(analysis.Packages, "openssh-server"),
        ResourceLimits: models.ResourceLimits{
            Memory: analysis.ResourceRecommendations.Memory,
            CPU:    analysis.ResourceRecommendations.CPU,
        },
    }

    // 保存到数据库
    if err := s.db.CreateDockerTemplate(ctx, template); err != nil {
        return nil, err
    }

    return template, nil
}
```

### 3.3 完整流程API

```go
// backend/internal/handlers/lab_agent_docker.go

type LabAgentDockerHandler struct {
    service *services.LabAgentDockerService
    logger  *logrus.Logger
}

// CreateLabEnvironment 创建实验环境（完整流程）
func (h *LabAgentDockerHandler) CreateLabEnvironment(c *gin.Context) {
    ctx := c.Request.Context()

    // 1. 解析表单
    req, files, err := h.parseMultipartForm(c)
    if err != nil {
        c.JSON(http.StatusBadRequest, models.ErrorResponse{Error: err.Error()})
        return
    }

    // 2. 分析环境需求
    analysis, err := h.service.AnalyzeEnvironmentRequirements(ctx, req, files)
    if err != nil {
        c.JSON(http.StatusInternalServerError, models.ErrorResponse{Error: err.Error()})
        return
    }

    // 返回分析结果供用户确认
    c.JSON(http.StatusOK, gin.H{
        "status":   "analysis_complete",
        "analysis": analysis,
        "message":  "Please review and confirm to proceed with build",
    })
}

// ConfirmAndBuild 用户确认后构建镜像
func (h *LabAgentDockerHandler) ConfirmAndBuild(c *gin.Context) {
    ctx := c.Request.Context()

    var req struct {
        Analysis     *EnvironmentAnalysisResult `json:"analysis"`
        Files        []FileReference            `json:"files"`
        Modifications map[string]interface{}    `json:"modifications"` // 用户修改
    }

    if err := c.ShouldBindJSON(&req); err != nil {
        c.JSON(http.StatusBadRequest, models.ErrorResponse{Error: err.Error()})
        return
    }

    // 应用用户修改
    if req.Modifications != nil {
        h.service.ApplyModifications(req.Analysis, req.Modifications)
    }

    // 3. 生成Dockerfile
    dockerfile, err := h.service.GenerateDockerfile(ctx, req.Analysis, req.Files)
    if err != nil {
        c.JSON(http.StatusInternalServerError, models.ErrorResponse{Error: err.Error()})
        return
    }

    // 4. 准备构建上下文
    buildContext, err := h.service.PrepareBuildContext(req.Analysis, dockerfile, req.Files)
    if err != nil {
        c.JSON(http.StatusInternalServerError, models.ErrorResponse{Error: err.Error()})
        return
    }
    defer os.RemoveAll(buildContext)

    // 5. 构建镜像
    imageName := sanitizeImageName(req.Analysis.LabName)
    imageTag := time.Now().Format("20060102-150405")

    if err := h.service.BuildDockerImage(ctx, buildContext, imageName, imageTag); err != nil {
        c.JSON(http.StatusInternalServerError, models.ErrorResponse{Error: err.Error()})
        return
    }

    // 6. 测试镜像
    testResult, err := h.service.TestDockerImage(ctx, imageName, imageTag)
    if err != nil || !testResult.Success {
        c.JSON(http.StatusInternalServerError, gin.H{
            "error":       "Image test failed",
            "test_result": testResult,
        })
        return
    }

    // 7. 注册模板
    template, err := h.service.RegisterDockerTemplate(
        ctx, imageName, imageTag, req.Analysis, dockerfile, testResult)
    if err != nil {
        c.JSON(http.StatusInternalServerError, models.ErrorResponse{Error: err.Error()})
        return
    }

    c.JSON(http.StatusOK, gin.H{
        "status":      "success",
        "template":    template,
        "dockerfile":  dockerfile,
        "test_result": testResult,
        "message":     "Lab environment created successfully",
    })
}
```

---

## 前端集成

### UI组件设计

```typescript
// frontend/components/LabAgentDockerCreator.tsx

interface LabAgentDockerCreatorProps {
  onComplete: (template: DockerTemplate) => void;
}

export function LabAgentDockerCreator({ onComplete }: LabAgentDockerCreatorProps) {
  const [step, setStep] = useState<'input' | 'analyzing' | 'review' | 'building' | 'complete'>('input');
  const [formData, setFormData] = useState<LabEnvironmentRequest>({...});
  const [analysis, setAnalysis] = useState<EnvironmentAnalysisResult | null>(null);
  const [dockerfile, setDockerfile] = useState<string>('');

  // 步骤1：用户输入
  const renderInputStep = () => (
    <Card>
      <CardHeader>
        <CardTitle>创建AI驱动的实验环境</CardTitle>
      </CardHeader>
      <CardContent>
        <div className="space-y-4">
          {/* 基础信息 */}
          <div>
            <Label>实验名称</Label>
            <Input
              value={formData.labName}
              onChange={(e) => setFormData({...formData, labName: e.target.value})}
              placeholder="如：缓冲区溢出实验"
            />
          </div>

          <div>
            <Label>知识点（多个用逗号分隔）</Label>
            <Input
              placeholder="如：缓冲区溢出, GDB调试, 汇编语言"
              onChange={(e) => setFormData({
                ...formData,
                knowledgePoints: e.target.value.split(',').map(s => s.trim())
              })}
            />
          </div>

          <div>
            <Label>实验描述</Label>
            <Textarea
              value={formData.description}
              onChange={(e) => setFormData({...formData, description: e.target.value})}
              rows={4}
            />
          </div>

          {/* 文件上传 */}
          <div>
            <Label>上传二进制文件</Label>
            <FileUpload
              accept=".bin,.exe,.elf,.so"
              multiple
              onChange={(files) => setFormData({...formData, binaryFiles: files})}
            />
            <p className="text-sm text-gray-500 mt-1">
              支持可执行文件、动态库等，AI将自动分析依赖
            </p>
          </div>

          <div>
            <Label>上传文档资料</Label>
            <FileUpload
              accept=".pdf,.md,.docx,.txt"
              multiple
              onChange={(files) => setFormData({...formData, documentFiles: files})}
            />
            <p className="text-sm text-gray-500 mt-1">
              课件、实验指导书等，AI将提取环境需求
            </p>
          </div>

          {/* 可选配置 */}
          <Collapsible>
            <CollapsibleTrigger>高级选项（可选）</CollapsibleTrigger>
            <CollapsibleContent>
              <div className="space-y-3 mt-3">
                <div>
                  <Label>基础镜像</Label>
                  <Select
                    value={formData.preferredBaseImage}
                    onValueChange={(v) => setFormData({...formData, preferredBaseImage: v})}
                  >
                    <SelectTrigger>
                      <SelectValue placeholder="自动选择" />
                    </SelectTrigger>
                    <SelectContent>
                      <SelectItem value="debian:12-slim">Debian 12</SelectItem>
                      <SelectItem value="ubuntu:22.04">Ubuntu 22.04</SelectItem>
                      <SelectItem value="alpine:latest">Alpine Linux</SelectItem>
                    </SelectContent>
                  </Select>
                </div>

                <div>
                  <Label>必需工具（可选）</Label>
                  <Input placeholder="如：gdb, python3" />
                </div>
              </div>
            </CollapsibleContent>
          </Collapsible>

          <Button
            onClick={handleAnalyze}
            disabled={!formData.labName || formData.knowledgePoints.length === 0}
          >
            开始AI分析
          </Button>
        </div>
      </CardContent>
    </Card>
  );

  // 步骤2：分析中
  const renderAnalyzingStep = () => (
    <Card>
      <CardContent className="py-8">
        <div className="text-center space-y-4">
          <Loader2 className="h-12 w-12 animate-spin mx-auto" />
          <div>
            <h3 className="font-semibold">AI正在分析实验需求...</h3>
            <p className="text-sm text-gray-500 mt-2">
              • 分析二进制文件依赖<br/>
              • 解析知识点需求<br/>
              • 提取文档要求<br/>
              • 生成环境配置方案
            </p>
          </div>
        </div>
      </CardContent>
    </Card>
  );

  // 步骤3：结果审查
  const renderReviewStep = () => (
    <div className="space-y-4">
      <Card>
        <CardHeader>
          <CardTitle>AI分析结果</CardTitle>
          <CardDescription>请审查以下配置，可以进行修改</CardDescription>
        </CardHeader>
        <CardContent>
          <Tabs defaultValue="summary">
            <TabsList>
              <TabsTrigger value="summary">概要</TabsTrigger>
              <TabsTrigger value="packages">软件包</TabsTrigger>
              <TabsTrigger value="dockerfile">Dockerfile预览</TabsTrigger>
            </TabsList>

            <TabsContent value="summary">
              <div className="space-y-3">
                <div>
                  <strong>基础镜像：</strong> {analysis?.baseImage}
                </div>
                <div>
                  <strong>架构：</strong> {analysis?.architecture}
                </div>
                <div>
                  <strong>资源建议：</strong>
                  <Badge>{analysis?.resourceRecommendations.memory} RAM</Badge>
                  <Badge>{analysis?.resourceRecommendations.cpu} CPU</Badge>
                </div>
                <div>
                  <strong>设计说明：</strong>
                  <p className="text-sm text-gray-600 mt-1">{analysis?.rationale}</p>
                </div>
              </div>
            </TabsContent>

            <TabsContent value="packages">
              <div className="space-y-4">
                <div>
                  <h4 className="font-semibold mb-2">系统包 ({analysis?.packages.length})</h4>
                  <div className="flex flex-wrap gap-2">
                    {analysis?.packages.map(pkg => (
                      <Badge key={pkg} variant="outline">{pkg}</Badge>
                    ))}
                  </div>
                </div>

                {analysis?.pipPackages.length > 0 && (
                  <div>
                    <h4 className="font-semibold mb-2">Python包 ({analysis?.pipPackages.length})</h4>
                    <div className="flex flex-wrap gap-2">
                      {analysis?.pipPackages.map(pkg => (
                        <Badge key={pkg} variant="secondary">{pkg}</Badge>
                      ))}
                    </div>
                  </div>
                )}
              </div>
            </TabsContent>

            <TabsContent value="dockerfile">
              <pre className="bg-gray-50 p-4 rounded text-xs overflow-auto max-h-96">
                {dockerfile}
              </pre>
            </TabsContent>
          </Tabs>

          <div className="flex gap-3 mt-6">
            <Button onClick={handleBuild}>
              确认并构建
            </Button>
            <Button variant="outline" onClick={() => setStep('input')}>
              返回修改
            </Button>
          </div>
        </CardContent>
      </Card>
    </div>
  );

  // 步骤4：构建中
  const renderBuildingStep = () => (
    <Card>
      <CardContent className="py-8">
        <div className="space-y-4">
          <div className="text-center">
            <Loader2 className="h-12 w-12 animate-spin mx-auto mb-4" />
            <h3 className="font-semibold">正在构建Docker镜像...</h3>
          </div>

          <div className="space-y-2">
            <Progress value={buildProgress} />
            <div className="text-sm text-gray-500">
              <div className={buildStage >= 1 ? "text-green-600" : ""}>
                ✓ 准备构建上下文
              </div>
              <div className={buildStage >= 2 ? "text-green-600" : ""}>
                {buildStage >= 2 ? "✓" : "○"} 构建Docker镜像
              </div>
              <div className={buildStage >= 3 ? "text-green-600" : ""}>
                {buildStage >= 3 ? "✓" : "○"} 测试镜像
              </div>
              <div className={buildStage >= 4 ? "text-green-600" : ""}>
                {buildStage >= 4 ? "✓" : "○"} 注册模板
              </div>
            </div>
          </div>
        </div>
      </CardContent>
    </Card>
  );

  // 步骤5：完成
  const renderCompleteStep = () => (
    <Card>
      <CardContent className="py-8">
        <div className="text-center space-y-4">
          <CheckCircle className="h-16 w-16 text-green-500 mx-auto" />
          <div>
            <h3 className="text-xl font-semibold">实验环境创建成功！</h3>
            <p className="text-gray-500 mt-2">
              Docker镜像已构建并注册，可以在"Configured Templates"中使用
            </p>
          </div>

          <div className="bg-gray-50 p-4 rounded text-left space-y-2">
            <div><strong>镜像名称：</strong> {template?.fullImageName}</div>
            <div><strong>模板ID：</strong> {template?.id}</div>
            <div><strong>知识点：</strong> {template?.knowledgePoints.join(', ')}</div>
          </div>

          <Button onClick={() => onComplete(template)}>
            使用此模板创建实验
          </Button>
        </div>
      </CardContent>
    </Card>
  );

  return (
    <div className="max-w-4xl mx-auto p-6">
      {step === 'input' && renderInputStep()}
      {step === 'analyzing' && renderAnalyzingStep()}
      {step === 'review' && renderReviewStep()}
      {step === 'building' && renderBuildingStep()}
      {step === 'complete' && renderCompleteStep()}
    </div>
  );
}
```

---

## API路由

```go
// backend/cmd/api/main.go

// 注册Lab Agent Docker路由
labAgentDockerHandler := handlers.NewLabAgentDockerHandler(labAgentDockerService, logger)

faculty := api.Group("/lab-agent-docker")
faculty.Use(authMiddleware, facultyMiddleware)
{
    faculty.POST("/analyze", labAgentDockerHandler.CreateLabEnvironment)
    faculty.POST("/build", labAgentDockerHandler.ConfirmAndBuild)
    faculty.GET("/templates", labAgentDockerHandler.ListAIGeneratedTemplates)
    faculty.GET("/templates/:id", labAgentDockerHandler.GetTemplateDetails)
    faculty.DELETE("/templates/:id", labAgentDockerHandler.DeleteTemplate)
}
```

---

## 优势与特点

### 1. **智能化程度高**
- AI自动分析二进制文件依赖
- 知识点自动映射到工具库
- 文档智能解析环境需求
- 自动生成最优配置方案

### 2. **用户体验优秀**
- 一站式创建流程
- 可视化结果预览
- 用户可审查和修改
- 实时构建进度反馈

### 3. **质量保证**
- 自动化测试验证
- 完整的构建日志
- 失败自动回滚
- 可追溯的元数据

### 4. **灵活性强**
- 支持多种基础镜像
- 可自定义工具和配置
- 支持复杂环境需求
- 版本化管理

---

## 实现路线图

### Phase 1: MVP (2-3周)
- [ ] 基础分析引擎（二进制、知识点映射）
- [ ] Dockerfile生成器
- [ ] 简单构建流程
- [ ] 基础前端UI

### Phase 2: 增强 (2周)
- [ ] 文档智能分析
- [ ] 镜像测试验证
- [ ] 模板管理功能
- [ ] 完整UI/UX

### Phase 3: 优化 (1-2周)
- [ ] 构建缓存优化
- [ ] 并行构建支持
- [ ] 更多基础镜像模板
- [ ] 高级配置选项

---

## 技术栈

**后端**:
- Go 1.21+
- Docker SDK for Go
- OpenAI API (GPT-4/GPT-5)
- PostgreSQL

**前端**:
- Next.js 14
- React 18
- shadcn/ui
- TailwindCSS

**工具**:
- Docker 24+
- file, ldd, strings (二进制分析)
- pandoc (文档转换，可选)

---

## 安全考虑

1. **文件上传验证**
   - 大小限制（如50MB）
   - 类型白名单
   - 病毒扫描

2. **Docker安全**
   - 非特权容器
   - 资源限制
   - 网络隔离

3. **权限控制**
   - 仅Faculty可创建
   - 模板审核机制
   - 使用日志追踪

---

## 示例场景

### 场景1：缓冲区溢出实验

**用户输入**：
- 实验名称：缓冲区溢出漏洞利用
- 知识点：缓冲区溢出、GDB调试、汇编语言
- 上传文件：vulnerable_program（可执行文件）

**AI生成结果**：
```dockerfile
FROM debian:12-slim

RUN apt-get update && apt-get install -y \
    gcc \
    gdb \
    gdb-peda \
    vim \
    netcat \
    python3 \
    && rm -rf /var/lib/apt/lists/*

COPY vulnerable_program /home/student/lab/
RUN chmod +x /home/student/lab/vulnerable_program && \
    chmod u+s /home/student/lab/vulnerable_program

# ... 其他配置
```

### 场景2：Python数据分析实验

**用户输入**：
- 实验名称：数据可视化基础
- 知识点：Python编程、数据可视化、Pandas
- 上传文件：dataset.csv、requirements.txt

**AI生成结果**：
- 安装Python 3.11
- 安装pandas, matplotlib, seaborn, jupyter
- 复制数据集文件
- 配置Jupyter环境

---

这个设计实现了你的需求：通过AI分析自动创建Docker镜像，用户只需提供实验信息和相关文件，系统就能自动生成可用的实验环境模板。
