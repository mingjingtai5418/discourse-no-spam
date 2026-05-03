#!/bin/bash

# Discourse 环境检查脚本
# 用于验证安装 Discourse 插件前的环境准备

echo "=========================================="
echo "Discourse 环境检查"
echo "=========================================="
echo ""

# 1. 检查操作系统
echo "📋 检查操作系统..."
if [[ "$OSTYPE" == "linux-gnu"* ]]; then
    echo "✅ Linux 系统"
    cat /etc/os-release | grep "^NAME\|^VERSION" | head -2
elif [[ "$OSTYPE" == "darwin"* ]]; then
    echo "✅ macOS 系统"
else
    echo "⚠️  未知操作系统: $OSTYPE"
fi
echo ""

# 2. 检查 Docker
echo "📋 检查 Docker..."
if command -v docker &> /dev/null; then
    DOCKER_VERSION=$(docker --version)
    echo "✅ Docker 已安装: $DOCKER_VERSION"

    # 检查 Docker 运行状态
    if docker info &> /dev/null; then
        echo "✅ Docker 运行正常"
    else
        echo "⚠️  Docker 未运行或需要 sudo 权限"
    fi
else
    echo "❌ Docker 未安装"
fi
echo ""

# 3. 检查 Discourse 相关进程
echo "📋 检查 Discourse 相关进程..."
if pgrep -f "unicorn" > /dev/null; then
    echo "✅ Unicorn 进程运行中"
else
    echo "⚠️  Unicorn 进程未运行"
fi

if pgrep -f "sidekiq" > /dev/null; then
    echo "✅ Sidekiq 进程运行中"
else
    echo "⚠️  Sidekiq 进程未运行"
fi
echo ""

# 4. 检查 Ruby 环境
echo "📋 检查 Ruby 环境..."
if command -v ruby &> /dev/null; then
    RUBY_VERSION=$(ruby --version)
    echo "✅ Ruby 已安装: $RUBY_VERSION"
else
    echo "❌ Ruby 未安装"
fi

if command -v bundle &> /dev/null; then
    BUNDLE_VERSION=$(bundle --version)
    echo "✅ Bundler 已安装: $BUNDLE_VERSION"
else
    echo "❌ Bundler 未安装"
fi
echo ""

# 5. 检查 Discourse 目录结构
echo "📋 检查 Discourse 目录..."
DISCOURSE_PATHS=(
    "/var/www/discourse"
    "/var/discourse"
    "/opt/discourse"
    "$HOME/discourse"
    "$(pwd)"
)

FOUND=false
for path in "${DISCOURSE_PATHS[@]}"; do
    if [ -d "$path" ]; then
        echo "✅ 发现 Discourse 目录: $path"
        FOUND=true

        # 检查关键文件
        if [ -f "$path/config/application.rb" ]; then
            echo "   ✅ 应用程序配置文件存在"
        fi

        if [ -f "$path/Gemfile" ]; then
            echo "   ✅ Gemfile 存在"
        fi

        if [ -d "$path/plugins" ]; then
            echo "   ✅ plugins 目录存在"
            echo "   当前已安装的插件:"
            ls -1 "$path/plugins" 2>/dev/null | grep -E "^discourse-" | sed 's/^/      - /'
        fi
        break
    fi
done

if [ "$FOUND" = false ]; then
    echo "⚠️  未找到 Discourse 目录"
    echo "   请确保 Discourse 已正确安装"
fi
echo ""

# 6. 检查数据库连接
echo "📋 检查数据库..."
if command -v psql &> /dev/null; then
    echo "✅ PostgreSQL 客户端已安装"
else
    echo "⚠️  PostgreSQL 客户端未安装"
fi

# 检查 Redis
if command -v redis-cli &> /dev/null; then
    echo "✅ Redis 客户端已安装"
else
    echo "⚠️  Redis 客户端未安装"
fi
echo ""

# 7. 检查网络连接
echo "📋 检查网络连接..."
if ping -c 1 8.8.8.8 &> /dev/null; then
    echo "✅ 网络连接正常"
else
    echo "⚠️  网络连接可能有问题"
fi

# 检查 GitHub 连接
if curl -s --connect-timeout 5 https://github.com > /dev/null; then
    echo "✅ GitHub 连接正常"
else
    echo "⚠️  无法连接到 GitHub"
fi
echo ""

# 8. 检查磁盘空间
echo "📋 检查磁盘空间..."
df -h / | awk 'NR==2 {print "   总空间: "$2", 已用: "$3", 可用: "$4", 使用率: "$5}'
echo ""

# 9. 总结
echo "=========================================="
echo "环境检查完成"
echo "=========================================="
echo ""
echo "💡 提示:"
echo "   - 如果环境检查有 ❌ 项，请先解决相关问题"
echo "   - 标准 Discourse 安装路径: /var/www/discourse"
echo "   - 插件目录: /var/www/discourse/plugins"
echo "   - 使用 ./launcher  管理 Discourse 应用"
echo ""