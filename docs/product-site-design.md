# Wolverine Lab Portal 产品网站设计文档

## 1. 项目背景与目标
- **背景**：Wolverine 是一套为高校、训练营提供浏览器实验教学的门户，结合 Proxmox VE LXC 容器、Apache Guacamole 终端和 LDAP 单点登录，帮助学生获得一键启动的隔离实验环境。【F:README.md†L3-L33】【F:docs/ARCHITECTURE.md†L3-L41】
- **目标**：建设一个市场化产品网站，面向教育机构与培训部门，突出实验环境自动化、Guacamole 终端体验和教师管理能力，并提供转化路径（咨询、试用、企业合作与商店购买）。
- **约束**：
  - 网站使用 Node.js + Express + EJS 模板构建，部署在独立的 `product-site/` 目录。
  - 导航包含 `Features`、`Pricing`、`Enterprise`、`Store`、`Contact`、`Login` 六大入口。
  - 页面内容需真实反映 Wolverine 的核心功能和技术优势，确保与当前代码功能一致。

## 2. 品牌与视觉基调
- **品牌定位**：专业、现代、值得信赖，强调对教学基础设施的深刻理解。
- **色彩方案**：
  - 主色：深蓝 (#1E3A8A) —— 代表稳定与技术实力。
  - 辅色：荧光蓝 (#38BDF8) —— 强调行动按钮与数据要点。
  - 背景：浅灰 (#F3F4F6) 与白色，突出内容层级。
- **字体**：`"Inter", "Helvetica Neue", sans-serif`，搭配中英文段落使用。
- **组件风格**：圆角卡片、柔和阴影、层次化网格布局。

## 3. 导航结构
- 顶部固定导航栏，左侧放置 Wolverine 品牌标识与一句话标语；右侧为主菜单项及醒目的“Login”按钮。
- 滚动时导航保持阴影，方便快速跳转。

## 4. 页面信息架构

### 4.1 首页（`/`）
- **目的**：概述产品价值，突出核心卖点与关键数据。
- **布局**：
  1. **Hero 区**：标题“浏览器里的全功能实验室”，副标题概述 LXC 克隆、Guacamole 终端与 LDAP 单点登录；包含“Explore Features”按钮跳转到 `Features` 页面。
  2. **关键数据横条**：展示平均实例启动时间、部署案例数量、集成服务数量等数据点。
  3. **核心优势卡片**：三列卡片，介绍“容器级隔离”、“终端体验”、“教师内容管理”，引用 README 与架构文档中的描述。【F:README.md†L8-L33】【F:docs/ARCHITECTURE.md†L13-L61】
  4. **工作流程时间线**：展示登录、启动实验、终端接入、教师管理四个步骤，加深理解。【F:docs/ARCHITECTURE.md†L63-L121】
  5. **客户推荐语**：引用虚构高校负责人评价，提升信任。

### 4.2 Features 页面（`/features`）
- **目的**：深入阐述核心功能模块。
- **布局**：
  1. **分段模块**：每个模块包含标题、说明、技术细节列表。
     - 单点登录与用户同步（参照 README 认证流程）。【F:README.md†L8-L18】
     - LXC 生命周期自动化（引用架构文档启动流程）。【F:docs/ARCHITECTURE.md†L63-L110】
     - Guacamole 终端整合与安全令牌（引用 README/架构）。【F:README.md†L14-L33】【F:docs/ARCHITECTURE.md†L111-L120】
     - 教学内容管理与 Markdown 支持。【F:README.md†L19-L33】
  2. **技术栈展示**：用徽章列出 Next.js、Go、PostgreSQL、Proxmox VE、Guacamole、LDAP 等组件。
  3. **后台任务说明**：说明清理策略、实例重置能力。【F:docs/ARCHITECTURE.md†L123-L141】

### 4.3 Pricing 页面（`/pricing`）
- **目的**：提供不同规模机构的套餐信息。
- **布局**：
  1. 三个价格卡片：`Campus Essentials`、`Bootcamp Plus`、`Research Enterprise`。
  2. 每个卡片列出 LXC 模板数量、并发实例、教师席位、支持级别等条目；突出 LDAP、Guacamole、PVE 集成范围。
  3. CTA 区块：引导联系销售或预订演示。

### 4.4 Enterprise 页面（`/enterprise`）
- **目的**：专门服务大规模高校/企业培训团队。
- **布局**：
  1. **Hero 标题**：“面向万人级实验教学的企业方案”。
  2. **特性网格**：SLA、私有部署选项、合规性（FERPA/GDPR 指引）、多集群联邦管理。
  3. **案例叙事**：描述一个虚构大学如何使用 Wolverine 连接多个 Proxmox 集群。
  4. **行动区**：企业咨询表单入口按钮。

### 4.5 Store 页面（`/store`）
- **目的**：展示附加服务与商品（例如培训包、实施服务、Guacamole 托管）。
- **布局**：
  1. 产品网格卡片，包含图片占位、名称、简介、价格或联系按钮。
  2. 产品示例：`快速部署服务包`、`实验内容模板库`、`Guacamole 云托管`、`PVE 集群健康巡检`。
  3. 底部引导联系以定制采购组合。

### 4.6 Contact 页面（`/contact`）
- **目的**：提供联系渠道和销售表单。
- **布局**：
  1. 说明文本，提供 sales 与 support 邮箱、电话。
  2. 表单字段：姓名、机构、邮箱、需求类型、消息；提交按钮（前端静态呈现，提示发送到 `hello@wolverine.edu`）。
  3. 辅助信息：办公时间、响应承诺、常见问题链接。

### 4.7 Login 页面（`/login`）
- **目的**：演示 Wolverine Portal 登录入口风格。
- **布局**：
  1. 说明单点登录流程及 LDAP 校验方式。【F:docs/ARCHITECTURE.md†L63-L92】
  2. 表单字段：学号/员工号、密码；下方提供“了解我们如何保护凭据”的链接，简述 Cookie 与 JWT 安全策略。【F:docs/ARCHITECTURE.md†L63-L78】
  3. 侧边优势卡：强调 24h token 有效期、SameSite=Lax、HTTP-only Cookie 等。

## 5. 技术实现
- **框架**：Node.js + Express.js 负责路由与静态资源；EJS 作为模板引擎。
- **结构**：
  - `product-site/server.js`：设置 Express 应用、注册公共导航数据、渲染视图。
  - `product-site/views/`：
    - `partials/`：`head.ejs`（通用 `<head>`）、`header.ejs`、`footer.ejs`。
    - 各页面模板：`home.ejs`、`features.ejs` 等。
  - `product-site/public/styles.css`：全局样式，包括色彩、排版、组件、响应式适配。
- **可访问性**：语义化标签、为按钮提供 `aria-label`、对比度遵守 WCAG 标准。
- **响应式设计**：使用 CSS Grid 与 Flexbox，针对移动端折叠菜单为垂直布局。
- **国际化预留**：文本采用数据结构集中管理，可后续接入多语言 JSON。

## 6. 内容来源映射
- 功能描述引用 README 的核心能力与架构文档流程，确保营销内容与实际能力一致。【F:README.md†L8-L49】【F:docs/ARCHITECTURE.md†L13-L141】
- 安全策略、技术栈均来自现有文档描述，不虚构不存在的模块。

## 7. 后续扩展建议
- 接入实际表单后端，触发 CRM 工作流。
- 增加案例博客与新闻动态路由。
- 为产品卡添加库存管理与在线支付集成。


## 8. 部署与容器化方案
- **镜像构建**：`product-site/Dockerfile` 基于 `node:20-alpine`，安装生产依赖并以 `node server.js` 启动，默认暴露 `4000` 端口。
- **Docker Compose**：`product-site/docker-compose.yml` 提供单服务栈，执行 `docker compose up --build` 即可在本地映射 `http://localhost:4000`。
- **体积优化**：通过 `.dockerignore` 排除 `node_modules`、日志与本地配置，避免将开发缓存复制进镜像。
- **配置扩展**：需要调整端口或运行模式时，在 Compose 中覆写 `environment` 或挂载 `.env`；生产可在反向代理后运行，保持 Express 无状态。
