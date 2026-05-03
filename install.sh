#!/bin/bash

# Discourse Aliyun Moderation Plugin Installation Script
# 模拟正常安装插件的完整流程

set -e

echo "=========================================="
echo "Discourse 阿里云内容审核插件安装向导"
echo "=========================================="
echo ""

# 1. 检查环境
echo "📋 第1步：检查当前环境..."
echo "----------------------------------------"
echo "当前目录: $(pwd)"
echo "当前用户: $(whoami)"
echo "Ruby版本: $(ruby --version 2>/dev/null || echo '未安装')"
echo "Bundle版本: $(bundle --version 2>/dev/null || echo '未安装')"
echo ""

# 2. 检查 Discourse 安装
echo "📋 第2步：检查 Discourse 安装..."
echo "----------------------------------------"
if [ -d "/var/www/discourse" ]; then
    echo "✅ Discourse 安装目录存在: /var/www/discourse"
    cd /var/www/discourse
else
    echo "⚠️  未找到标准 Discourse 安装目录"
    echo "请确保 Discourse 已正确安装"
    exit 1
fi

# 3. 检查插件目录
echo ""
echo "📋 第3步：检查插件目录..."
echo "----------------------------------------"
PLUGIN_DIR="/var/www/discourse/plugins"

if [ -d "$PLUGIN_DIR" ]; then
    echo "✅ 插件目录存在: $PLUGIN_DIR"
    echo "当前已安装的插件:"
    ls -1 "$PLUGIN_DIR" | grep -E "\.git$|discourse-" | sed 's/\.git$//' | while read plugin; do
        echo "  - $plugin"
    done
else
    echo "❌ 插件目录不存在: $PLUGIN_DIR"
    exit 1
fi

# 4. 克隆或更新插件
echo ""
echo "📋 第4步：安装 discourse-aliyun-moderation 插件..."
echo "----------------------------------------"

PLUGIN_PATH="$PLUGIN_DIR/discourse-no-spam"

if [ -d "$PLUGIN_PATH/.git" ]; then
    echo "插件已存在，正在更新..."
    cd "$PLUGIN_PATH"
    git pull origin main
    echo "✅ 插件已更新"
else
    echo "正在克隆插件..."
    cd "$PLUGIN_DIR"
    git clone https://github.com/mingjingtai5418/discourse-no-spam.git
    echo "✅ 插件已克隆"
fi

# 5. 检查插件文件结构
echo ""
echo "📋 第5步：验证插件文件结构..."
echo "----------------------------------------"

REQUIRED_FILES=(
    "plugin.rb"
    "config/settings.yml"
    "app/jobs/aliyun_moderation_check.rb"
    "app/models/aliyun_client.rb"
    "app/models/moderation_service.rb"
)

ALL_FILES_EXIST=true

for file in "${REQUIRED_FILES[@]}"; do
    if [ -f "$PLUGIN_PATH/$file" ]; then
        echo "✅ $file"
    else
        echo "❌ $file (缺失)"
        ALL_FILES_EXIST=false
    fi
done

if [ "$ALL_FILES_EXIST" = false ]; then
    echo ""
    echo "❌ 插件文件不完整，安装失败"
    exit 1
fi

echo ""
echo "✅ 所有必需文件都存在"

# 6. 检查 bundle 依赖
echo ""
echo "📋 第6步：检查 Ruby 依赖..."
echo "----------------------------------------"
cd /var/www/discourse
bundle check > /dev/null 2>&1
if [ $? -eq 0 ]; then
    echo "✅ Ruby 依赖已安装"
else
    echo "正在安装 Ruby 依赖..."
    bundle install
    echo "✅ Ruby 依赖安装完成"
fi

# 7. 运行数据库迁移
echo ""
echo "📋 第7步：运行数据库迁移..."
echo "----------------------------------------"
echo "⚠️  注意：此操作需要谨慎，可能需要停机时间"
echo "在生产环境中，建议先备份数据库"

read -p "是否继续运行数据库迁移? (y/n) " -n 1 -r
echo
if [[ $REPLY =~ ^[Yy]$ ]]; then
    echo "运行数据库迁移..."
    bundle exec rake db:migrate

    if [ $? -eq 0 ]; then
        echo "✅ 数据库迁移成功"
    else
        echo "❌ 数据库迁移失败"
        exit 1
    fi
else
    echo "跳过数据库迁移"
fi

# 8. 检查插件激活
echo ""
echo "📋 第8步：检查插件激活状态..."
echo "----------------------------------------"

# 尝试加载插件（不执行迁移）
LOAD_PLUGINS=0 bundle exec ruby -e "
require './config/environment'
puts '正在检查插件...'
plugin = Discourse::PluginRegistry.plugins.find { |p| p.name == 'discourse-aliyun-moderation' }
if plugin
  puts '✅ 插件已成功加载: ' + plugin.name
  puts '   版本: ' + plugin.version.to_s
else
  puts '❌ 插件未找到'
  exit 1
end
"

if [ $? -eq 0 ]; then
    echo "✅ 插件检查通过"
else
    echo "❌ 插件加载失败"
    exit 1
fi

# 9. 创建站点的插件设置
echo ""
echo "📋 第9步：配置插件设置..."
echo "----------------------------------------"
echo "请在 Discourse 管理后台配置以下设置:"
echo ""
echo "1. aliyun_moderation_enabled = true"
echo "2. aliyun_access_key_id = 您的阿里云AccessKey ID"
echo "3. aliyun_access_key_secret = 您的阿里云AccessKey Secret"
echo "4. aliyun_endpoint = green.cn-shanghai.aliyuncs.com"
echo "5. aliyun_threshold_porn = 0.8"
echo "6. aliyun_action_on_violation = flag"
echo ""

# 10. 重建应用（可选）
echo ""
echo "📋 第10步：重建 Discourse 应用..."
echo "----------------------------------------"
echo "⚠️  这是最后一步，可能需要较长时间"
echo "建议在低峰时段执行"

read -p "是否现在重建应用? (y/n) " -n 1 -r
echo
if [[ $REPLY =~ ^[Yy]$ ]]; then
    echo "开始重建应用..."
    cd /var/www/discourse
    ./launcher rebuild app

    if [ $? -eq 0 ]; then
        echo "✅ 应用重建成功"
        echo ""
        echo "=========================================="
        echo "🎉 插件安装完成！"
        echo "=========================================="
        echo ""
        echo "请访问 Discourse 管理后台 > 插件设置页面"
        echo "配置阿里云内容审核插件的参数"
    else
        echo "❌ 应用重建失败"
        exit 1
    fi
else
    echo "已跳过应用重建"
    echo "请稍后手动执行: ./launcher rebuild app"
fi

echo ""
echo "=========================================="
echo "安装模拟流程完成"
echo "=========================================="