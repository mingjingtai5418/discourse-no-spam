# Discourse Aliyun Moderation Plugin

阿里云内容审核 Discourse 插件

## 功能特性

- 支持文本内容审核
- 支持图片内容审核
- 支持多种违规类型检测：色情、暴恐、涉政、广告、违禁品
- 可配置的置信度阈值
- 多种审核动作：标记待审、放入审核队列、直接拦截、仅警告用户
- 支持信任等级和用户组豁免
- 帖子编辑时自动审核
- 完整的日志记录

## 安装方法

1. 克隆插件到 Discourse 插件目录：

```bash
cd /var/discourse/plugins
git clone https://github.com/yourusername/discourse-aliyun-moderation.git
```

2. 重新构建 Discourse：

```bash
cd /var/discourse
./launcher rebuild app
```

## 配置说明

### 基础配置

| 设置项 | 说明 | 默认值 |
|--------|------|--------|
| `aliyun_moderation_enabled` | 启用插件 | `false` |
| `aliyun_access_key_id` | 阿里云 AccessKey ID | - |
| `aliyun_access_key_secret` | 阿里云 AccessKey Secret | - |
| `aliyun_endpoint` | 服务接入地址 | `green.cn-shanghai.aliyuncs.com` |
| `aliyun_service_type` | 审核服务类型 | `comment` |

### 阈值配置

| 设置项 | 说明 | 默认值 |
|--------|------|--------|
| `aliyun_threshold_porn` | 色情内容阈值 (0.0-1.0) | `0.8` |
| `aliyun_threshold_terrorism` | 暴恐内容阈值 (0.0-1.0) | `0.7` |
| `aliyun_threshold_political` | 涉政内容阈值 (0.0-1.0) | `0.7` |
| `aliyun_threshold_ad` | 广告内容阈值 (0.0-1.0) | `0.75` |
| `aliyun_threshold_contraband` | 违禁内容阈值 (0.0-1.0) | `0.75` |

### 审核动作

| 设置项 | 说明 | 可选值 |
|--------|------|--------|
| `aliyun_action_on_violation` | 违规处理动作 | `flag`, `queue`, `block`, `warn` |

动作说明：
- `flag` - 自动将帖子标记为需人工审核
- `queue` - 将帖子隐藏并放入审核队列
- `block` - 直接阻止帖子发布
- `warn` - 仅在编辑器中弹窗警告用户

### 豁免配置

| 设置项 | 说明 | 默认值 |
|--------|------|--------|
| `aliyun_exempt_trust_level` | 跳过审核的最低信任等级 | `3` |
| `aliyun_exempt_groups` | 跳过审核的用户组 ID | - |

## API 参考

插件使用阿里云内容安全服务：

- 文本审核 API：[阿里云文本审核文档](https://help.aliyun.com/document_detail/28417.html)
- 图片审核 API：[阿里云图片审核文档](https://help.aliyun.com/document_detail/28417.html)

## 参考项目

- [discourse-perspective-api](https://github.com/discourse/discourse-perspective-api) - Google Perspective API 集成
- [Moderation API Plugin](https://github.com/discourse) - 商业审核 API 集成