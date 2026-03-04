# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## 基本约束

- 始终使用中文进行交流和编写注释
- 禁止删除项目目录或执行任何可能导致项目文件大面积丢失的操作
- 临时生成的代码文件、日志文件、临时文档等必须以 `test_` 开头命名
- 不要直接修改 `src/sdks/tableau/apis/` 下的 API 定义文件，除非明确要求

## 项目概述

Tableau MCP Server 是一个基于 Model Context Protocol (MCP) 的服务端，为 AI 助手提供与 Tableau 平台交互的能力。项目使用 TypeScript 编写，支持 stdio 和 HTTP 两种传输模式，提供 16 个 MCP 工具用于查询数据源、视图、工作簿和 Pulse 指标等。近期增加了基于 MySQL 的 secret_key 多租户授权机制。

## 构建命令

```bash
# 安装依赖
npm ci

# 构建（生产）
npm run build

# 构建（开发，带 sourcemap）
npm run build:dev

# 运行（stdio 模式）
node build/index.js

# 运行（HTTP 模式，端口 3927）
npm run start:http

# 单元测试
npm test

# E2E 测试（需要 Tableau 服务器）
npm run test:e2e

# 测试覆盖率
npm run coverage

# Lint
npm run lint

# MCP Inspector 调试
npm run inspect          # stdio 模式
npm run inspect:http     # HTTP 模式

# 构建跨平台可执行文件
npm run build:binary
```

## 架构

```
请求 → [stdio | HTTP(Express)] → McpServer → Tool.logAndExecute()
                                                  ↓
                                         validateSecretKey() (MySQL)
                                                  ↓
                                         Tableau REST API (Zodios)
                                                  ↓
                                         CallToolResult → 客户端
```

### 核心模块

- **`src/index.ts`** — 入口，根据 `TRANSPORT` 环境变量选择 stdio 或 HTTP 传输
- **`src/server.ts`** — MCP Server 实现，注册所有工具
- **`src/config.ts`** — 配置管理，从环境变量解析为 `Config` 类
- **`src/tools/tool.ts`** — 工具基类，封装 Zod 校验、secret_key 鉴权、日志和执行逻辑
- **`src/tools/`** — 16 个工具按功能分目录：datasource、views、workbooks、pulse、contentExploration
- **`src/sdks/tableau/`** — Tableau REST API SDK（Zodios），含请求拦截器和类型定义
- **`src/server/express.ts`** — HTTP 传输的 Express 服务器和会话管理
- **`src/server/oauth/`** — OAuth 认证流程实现
- **`src/authorization/authorizationService.ts`** — secret_key 验证（MySQL 查询）
- **`src/database/database.ts`** — MySQL 连接池管理

### 认证方式

支持多种 Tableau 认证：PAT、JWT (Direct Trust)、OAuth (JWE)、Connected Apps、UAT。

## 开发约定

- **新增工具**：在 `src/tools/` 下创建目录，实现 `Tool<T>` 类，在 `src/tools/tools.ts` 的 `toolFactories` 中注册。每个工具必须包含 `secret_key: z.string()` 参数。
- **ESLint 规则**：强制单引号、禁止 `console.log`（仅允许 warn/error）、要求显式函数返回类型。
- **测试文件**：单元测试与源码同目录，文件名 `*.test.ts`；E2E 测试在 `tests/` 目录，使用独立的 vitest 配置。
- **Commit 格式**：`@W-<TICKET>: <description>`
- **构建产物**：esbuild 输出到 `build/` 目录，不要提交构建产物。
- **环境变量**：数据库相关配置通过 `DATABASE_HOST`、`DATABASE_PORT`、`DATABASE_NAME`、`DATABASE_USER`、`DATABASE_PASSWORD` 传入。
