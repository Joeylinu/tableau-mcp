#!/bin/bash
# 创建带启动脚本的便携式 tar.gz 包
# 用户体验类似单文件可执行程序，但不需要 Docker

set -e

VERSION=$(node -p "require('./package.json').version")
DIST_DIR="dist-portable"
PACKAGE_NAME="tableau-mcp-portable-${VERSION}"

echo "📦 构建便携式 tar.gz 包"
echo "   版本: ${VERSION}"
echo ""

# 清理
echo "🧹 清理旧文件..."
rm -rf "${DIST_DIR}"
mkdir -p "${DIST_DIR}/${PACKAGE_NAME}"

# 构建项目
echo "🔨 构建项目..."
npm run build

# 复制必要文件
echo "📋 复制文件..."
cp -r build "${DIST_DIR}/${PACKAGE_NAME}/"
cp package.json "${DIST_DIR}/${PACKAGE_NAME}/"
cp package-lock.json "${DIST_DIR}/${PACKAGE_NAME}/"

# 不复制额外文档和配置文件

# 安装生产依赖
echo "📦 安装生产依赖..."
cd "${DIST_DIR}/${PACKAGE_NAME}"
npm ci --omit=dev --production --quiet
cd ../..

# 创建启动脚本
echo "🔧 创建启动脚本..."
cat > "${DIST_DIR}/${PACKAGE_NAME}/tableau-mcp" << 'SCRIPT'
#!/bin/bash
# Tableau MCP Server 启动脚本

set -e

SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
NODE_BIN="node"

# 颜色输出
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

# 检查 Node.js
if ! command -v node &> /dev/null; then
    echo -e "${RED}❌ 错误: Node.js 未安装${NC}"
    echo ""
    echo "请先安装 Node.js 22+:"
    echo "  macOS: brew install node@22"
    echo "  Linux: https://nodejs.org/en/download/"
    echo ""
    exit 1
fi

# 检查 Node.js 版本
NODE_VERSION=$(node -v | cut -d'v' -f2 | cut -d'.' -f1)
if [ "$NODE_VERSION" -lt 22 ]; then
    echo -e "${YELLOW}⚠️  警告: Node.js 版本过低 (当前: $(node -v), 需要: 22+)${NC}"
    echo ""
fi

# 默认使用 .env 文件
ENV_FILE="${1:-.env}"

if [ ! -f "$SCRIPT_DIR/$ENV_FILE" ]; then
    # 如果参数是绝对路径
    if [ -f "$ENV_FILE" ]; then
        ENV_FILE_ABS="$ENV_FILE"
    else
        echo -e "${RED}❌ 错误: 配置文件不存在: $ENV_FILE${NC}"
        echo ""
        echo "用法: $0 [config-file]"
        echo ""
        echo "示例:"
        echo "  $0              # 使用默认的 .env 文件"
        echo "  $0 .env.site1   # 使用指定的配置文件"
        echo ""
        echo "快速开始:"
        echo "  1. 复制配置模板:"
        echo "     cp .env.site1.example .env"
        echo ""
        echo "  2. 编辑配置:"
        echo "     vim .env"
        echo ""
        echo "  3. 运行:"
        echo "     $0"
        echo ""
        exit 1
    fi
else
    ENV_FILE_ABS="$SCRIPT_DIR/$ENV_FILE"
fi

# 读取配置信息
HTTP_PORT=$(grep "^HTTP_PORT=" "$ENV_FILE_ABS" | cut -d'=' -f2 || echo "3927")
SITE_NAME=$(grep "^SITE_NAME=" "$ENV_FILE_ABS" | cut -d'=' -f2 || echo "unknown")
TRANSPORT=$(grep "^TRANSPORT=" "$ENV_FILE_ABS" | cut -d'=' -f2 || echo "stdio")

echo -e "${GREEN}🚀 启动 Tableau MCP Server${NC}"
echo "   配置文件: $ENV_FILE_ABS"
echo "   站点名称: $SITE_NAME"
if [ "$TRANSPORT" = "http" ]; then
    echo "   端口: $HTTP_PORT"
fi
echo ""

# 运行服务
exec node "$SCRIPT_DIR/build/index.js" "$ENV_FILE_ABS"
SCRIPT

chmod +x "${DIST_DIR}/${PACKAGE_NAME}/tableau-mcp"

# 创建 README
cat > "${DIST_DIR}/${PACKAGE_NAME}/README.md" << 'README'
# Tableau MCP Server - 便携版

## 快速开始

### 1. 检查 Node.js

确保已安装 Node.js 22+：

```bash
node --version  # 应该显示 v22.x.x 或更高
```

### 2. 运行

```bash
# 使用启动脚本（推荐）
./tableau-mcp .env

# 或直接运行
node build/index.js .env
```

### 3. 验证

访问：`http://localhost:3001/tableau-mcp`（端口根据配置文件中的 HTTP_PORT 决定）

## 配置文件说明

需要提前准备好 `.env` 配置文件，包含以下必需配置：

- `SITE_NAME` - 站点名称
- `SERVER` - Tableau Server 地址
- `AUTH` - 认证方式（pat）
- `PAT_NAME` / `PAT_VALUE` - Personal Access Token
- `TRANSPORT` - 传输方式（http）
- `HTTP_PORT` - 服务端口
- `DB_HOST` / `DB_PORT` / `DB_NAME` / `DB_USER` / `DB_PASSWORD` - 数据库配置（用于权限验证）

## 多实例运行

为不同站点创建不同的配置文件，然后分别启动：

```bash
./tableau-mcp .env.site1  # 终端 1
./tableau-mcp .env.site2  # 终端 2
```
README

# 创建压缩包
echo "📦 创建压缩包..."
cd "${DIST_DIR}"
tar -czf "../${PACKAGE_NAME}.tar.gz" "${PACKAGE_NAME}"
cd ..

PACKAGE_SIZE=$(du -h "${PACKAGE_NAME}.tar.gz" | cut -f1)

# 清理
rm -rf "${DIST_DIR}"

echo ""
echo "✅ 打包完成！"
echo ""
echo "📦 输出文件: ${PACKAGE_NAME}.tar.gz"
echo "📏 文件大小: ${PACKAGE_SIZE}"
echo ""
echo "📝 用户使用步骤："
echo "   1. 解压: tar -xzf ${PACKAGE_NAME}.tar.gz"
echo "   2. 进入: cd ${PACKAGE_NAME}"
echo "   3. 运行: ./tableau-mcp .env"
echo ""
echo "💡 提示：不需要 Docker，只需要 Node.js 22+"
echo ""
