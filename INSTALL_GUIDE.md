# Discourse 阿里云内容审核插件安装流程

## 完整安装步骤

### 方式一：标准安装（推荐）

#### 1. 环境准备

在安装插件之前，先检查当前环境：

```bash
# 检查 Docker 和 Discourse 是否正常运行
docker ps
cd /var/www/discourse && ./launcher status

# 检查磁盘空间
df -h /

# 检查网络连接
curl -I https://github.com
```

#### 2. 克隆插件到服务器

```bash
# 进入 Discourse 插件目录
cd /var/www/discourse/plugins

# 克隆插件仓库
sudo -u discourse git clone https://github.com/mingjingtai5418/discourse-no-spam.git

# 设置正确的权限
sudo chown -R discourse:discourse /var/www/discourse/plugins/discourse-no-spam
```

#### 3. 验证插件文件

```bash
# 检查插件目录结构
ls -la /var/www/discourse/plugins/discourse-no-spam/

# 确认关键文件存在
ls -la /var/www/discourse/plugins/discourse-no-spam/plugin.rb
ls -la /var/www/discourse/plugins/discourse-no-spam/config/settings.yml
```

#### 4. 运行数据库迁移

```bash
cd /var/www/discourse

# 加载所有插件（如果还没加载）
LOAD_PLUGINS=0 bundle exec rake plugin:pull_compatible_all

# 运行数据库迁移
sudo -u discourse bundle exec rake db:migrate
```

#### 5. 重建应用

```bash
cd /var/www/discourse

# 重建 Discourse 应用
sudo ./launcher rebuild app
```

这个过程可能需要 5-10 分钟，取决于服务器性能。

#### 6. 配置插件

插件安装并重建后，访问 Discourse 管理后台：

1. 进入 **管理 > 插件 (Admin > Plugins)**
2. 找到 "Aliyun Content Moderation" 插件
3. 点击 "设置 (Settings)" 配置以下参数：

**必需配置：**
- `aliyun_moderation_enabled`: `true` - 启用插件
- `aliyun_access_key_id`: 您的阿里云 AccessKey ID
- `aliyun_access_key_secret`: 您的阿里云 AccessKey Secret
- `aliyun_endpoint`: `green.cn-shanghai.aliyuncs.com` (根据您的区域)

**可选配置：**
- `aliyun_threshold_porn`: `0.8` - 色情内容阈值
- `aliyun_threshold_terrorism`: `0.7` - 暴恐内容阈值
- `aliyun_threshold_political`: `0.7` - 涉政内容阈值
- `aliyun_action_on_violation`: `flag` - 违规动作 (flag/queue/block/warn)

### 方式二：使用安装脚本

#### 1. 下载安装脚本

将 `install.sh` 上传到服务器的 `/tmp` 目录：

```bash
cd /tmp
wget https://raw.githubusercontent.com/mingjingtai5418/discourse-no-spam/main/install.sh
chmod +x install.sh
```

#### 2. 运行安装脚本

```bash
sudo ./install.sh
```

脚本会执行以下操作：
- 检查 Discourse 环境
- 克隆/更新插件
- 验证文件结构
- 提示运行数据库迁移
- 指导配置插件

### 方式三：本地测试安装（模拟）

在没有 Discourse 环境的本地机器上，可以使用 Ruby 脚本模拟验证：

```bash
# 在包含 discourse-no-spam 目录的父目录中运行
ruby discourse-no-spam/simulate_install.rb
```

这个脚本会验证：
- ✅ 插件目录结构
- ✅ Ruby 语法正确性
- ✅ settings.yml 配置完整性
- ✅ 必需文件是否存在
- ✅ plugin.rb 代码结构

### 验证安装成功

#### 1. 检查日志

```bash
# 查看 Discourse 日志
tail -f /var/www/discourse/log/production.log

# 或者在 Docker 中查看
docker logs -f discourse_app
```

如果看到类似以下内容，说明插件已加载：

```
Started GET "/admin/plugins" for 127.0.0.1 at ...
[DiscourseAliyunModeration] Plugin loaded successfully
```

#### 2. 测试发帖审核

1. 以普通用户身份创建一个新帖子，包含测试文本
2. 等待几秒钟，让后台任务完成审核
3. 检查帖子状态：
   - 如果配置了 `flag` - 帖子应该被标记
   - 如果配置了 `block` - 帖子应该被拦截
   - 查看管理后台的审核队列

#### 3. 查看审核日志

```bash
# 在 Rails 控制台中
cd /var/www/discourse
sudo -u discourse bundle exec rails c

# 查看最近的审核日志
Log.where.not(subject: nil).where("details LIKE ?", "%aliyun%").last(10)
```

### 常见问题排查

#### 错误 1：插件加载失败

```
ArgumentError: wrong number of arguments (given 1, expected 0)
```

**解决方案：** 更新到最新版本的插件代码，已修复此问题。

```bash
cd /var/www/discourse/plugins/discourse-no-spam
git pull origin main
./launcher rebuild app
```

#### 错误 2：API 调用失败

```
Net::OpenTimeout: execution expired
```

**可能原因：**
- 服务器无法访问阿里云 API
- 网络连接问题
- API 端点配置错误

**解决方案：**
1. 检查 `aliyun_endpoint` 设置是否正确
2. 测试网络连接：`ping green.cn-shanghai.aliyuncs.com`
3. 检查防火墙规则

#### 错误 3：审核动作不执行

**可能原因：**
- 帖子置信度未超过阈值
- 用户在豁免列表中
- 帖子类型不是 regular post

**解决方案：**
1. 降低阈值设置
2. 检查 `aliyun_exempt_trust_level` 和 `aliyun_exempt_groups`
3. 查看日志确认是否有跳过原因

### 卸载插件

如果需要卸载插件：

```bash
# 1. 停止 Discourse
cd /var/www/discourse
./launcher stop app

# 2. 删除插件目录
sudo rm -rf /var/www/discourse/plugins/discourse-no-spam

# 3. 重建应用
sudo ./launcher rebuild app
```

### 更新插件

```bash
# 1. 进入插件目录
cd /var/www/discourse/plugins/discourse-no-spam

# 2. 拉取最新代码
sudo -u discourse git pull origin main

# 3. 重建应用
cd /var/www/discourse
sudo ./launcher rebuild app
```

### 插件文件结构参考

```
discourse-no-spam/
├── plugin.rb                              # 主插件文件
├── README.md                              # 说明文档
├── LICENSE                                # 许可证
├── install.sh                             # 安装脚本（可选）
├── check_environment.sh                   # 环境检查脚本（可选）
├── simulate_install.rb                    # 模拟安装验证（可选）
├── config/
│   ├── settings.yml                       # 插件配置
│   └── locales/
│       └── server.en.yml                 # 多语言文件
├── app/
│   ├── jobs/
│   │   └── aliyun_moderation_check.rb    # 异步审核任务
│   ├── models/
│   │   ├── aliyun_client.rb              # 阿里云 API 客户端
│   │   └── moderation_service.rb          # 审核服务逻辑
│   └── controllers/
│       └── aliyun_moderation_controller.rb # API 控制器
└── assets/
    └── javascripts/
        └── initializers/
            └── aliyun-moderation.js       # 前端初始化
```

### 技术支持

如果遇到问题：

1. 查看 [GitHub Issues](https://github.com/mingjingtai5418/discourse-no-spam/issues)
2. 提供以下信息：
   - Discourse 版本
   - 插件版本
   - 完整的错误日志
   - 插件配置（非敏感信息）