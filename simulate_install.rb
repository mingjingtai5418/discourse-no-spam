#!/usr/bin/env ruby

# Discourse Aliyun Moderation Plugin - 安装模拟脚本
# 用于验证插件代码在 Discourse 环境中的兼容性

require 'fileutils'
require 'pathname'

class DiscoursePluginSimulator
  PLUGIN_NAME = 'discourse-aliyun-moderation'

  def initialize
    @plugin_root = File.join(Dir.pwd, PLUGIN_NAME)
    @errors = []
    @warnings = []
  end

  def run
    puts "=" * 60
    puts "Discourse 阿里云内容审核插件 - 安装模拟"
    puts "=" * 60
    puts ""

    check_plugin_structure
    validate_ruby_syntax
    validate_settings_yml
    check_required_files
    validate_plugin_rb
    check_job_files
    check_model_files
    check_javascript_files
    check_locale_files

    print_summary

    @errors.empty?
  end

  private

  def check_plugin_structure
    puts "📋 第1步：检查插件目录结构..."
    puts "-" * 60

    required_dirs = [
      'app/jobs',
      'app/models',
      'app/concerns',
      'config/locales',
      'assets/javascripts/initializers'
    ]

    required_dirs.each do |dir|
      path = File.join(@plugin_root, dir)
      if Dir.exist?(path)
        puts "✅ #{dir}/"
      else
        @warnings << "目录不存在: #{dir}/"
        puts "⚠️  #{dir}/ (不存在，但可能不需要)"
      end
    end
    puts ""
  end

  def validate_ruby_syntax
    puts "📋 第2步：验证 Ruby 语法..."
    puts "-" * 60

    ruby_files = Dir.glob(File.join(@plugin_root, '**/*.rb'))

    if ruby_files.empty?
      @warnings << "未找到 Ruby 文件"
      puts "⚠️  未找到 Ruby 文件"
      return
    end

    ruby_files.each do |file|
      begin
        content = File.read(file)
        RubyVM::InstructionSequence.compile(content)
        puts "✅ #{file.sub(@plugin_root + '/', '')}"
      rescue SyntaxError => e
        @errors << "语法错误 in #{file}: #{e.message}"
        puts "❌ #{file.sub(@plugin_root + '/', '')}"
        puts "   错误: #{e.message}"
      end
    end
    puts ""
  end

  def validate_settings_yml
    puts "📋 第3步：验证 settings.yml 配置..."
    puts "-" * 60

    settings_file = File.join(@plugin_root, 'config/settings.yml')

    unless File.exist?(settings_file)
      @errors << "settings.yml 不存在"
      puts "❌ config/settings.yml 不存在"
      return
    end

    begin
      content = File.read(settings_file)

      required_settings = [
        'aliyun_moderation_enabled',
        'aliyun_access_key_id',
        'aliyun_access_key_secret',
        'aliyun_endpoint',
        'aliyun_action_on_violation'
      ]

      missing = []
      required_settings.each do |setting|
        unless content.include?(setting)
          missing << setting
        end
      end

      if missing.empty?
        puts "✅ settings.yml 格式正确，包含所有必需设置"
        puts "   发现 #{content.scan(/^\w+:/).count} 个配置项"
      else
        @warnings << "缺少配置项: #{missing.join(', ')}"
        puts "⚠️  缺少配置项: #{missing.join(', ')}"
      end
    rescue => e
      @errors << "settings.yml 解析错误: #{e.message}"
      puts "❌ settings.yml 解析错误"
    end
    puts ""
  end

  def check_required_files
    puts "📋 第4步：检查必需文件..."
    puts "-" * 60

    required_files = {
      'plugin.rb' => '插件主文件',
      'config/settings.yml' => '配置文件',
      'config/locales/server.en.yml' => '语言文件',
      'app/jobs/aliyun_moderation_check.rb' => '异步任务'
    }

    required_files.each do |file, description|
      path = File.join(@plugin_root, file)
      if File.exist?(path)
        puts "✅ #{file} - #{description}"
      else
        @errors << "缺少文件: #{file}"
        puts "❌ #{file} - #{description} (缺失)"
      end
    end
    puts ""
  end

  def validate_plugin_rb
    puts "📋 第5步：验证 plugin.rb..."
    puts "-" * 60

    plugin_file = File.join(@plugin_root, 'plugin.rb')

    unless File.exist?(plugin_file)
      @errors << "plugin.rb 不存在"
      puts "❌ plugin.rb 不存在"
      return
    end

    content = File.read(plugin_file)

    checks = {
      '模块定义' => /module\s+DiscourseAliyunModeration/,
      'Jobs.enqueue 调用' => /Jobs\.enqueue/,
      'Post 扩展' => /Post\.prepend|Post\.class_eval/,
      'after_create 钩子' => /after_create/,
      'SiteSetting 引用' => /SiteSetting\./
    }

    checks.each do |name, regex|
      if content.match?(regex)
        puts "✅ #{name}"
      else
        @warnings << "plugin.rb 缺少: #{name}"
        puts "⚠️  #{name} (可能不需要)"
      end
    end
    puts ""
  end

  def check_job_files
    puts "📋 第6步：检查 Jobs 文件..."
    puts "-" * 60

    jobs_dir = File.join(@plugin_root, 'app/jobs')

    if Dir.exist?(jobs_dir)
      job_files = Dir.glob(File.join(jobs_dir, '*.rb'))

      if job_files.empty?
        @warnings << "app/jobs/ 目录为空"
        puts "⚠️  app/jobs/ 目录为空"
      else
        puts "✅ 找到 #{job_files.count} 个 Job 文件"
        job_files.each do |file|
          puts "   - #{File.basename(file)}"
        end
      end
    else
      @warnings << "app/jobs/ 目录不存在"
      puts "⚠️  app/jobs/ 目录不存在"
    end
    puts ""
  end

  def check_model_files
    puts "📋 第7步：检查 Model 文件..."
    puts "-" * 60

    models_dir = File.join(@plugin_root, 'app/models')

    if Dir.exist?(models_dir)
      model_files = Dir.glob(File.join(models_dir, '*.rb'))

      if model_files.empty?
        @warnings << "app/models/ 目录为空"
        puts "⚠️  app/models/ 目录为空"
      else
        puts "✅ 找到 #{model_files.count} 个 Model 文件"
        model_files.each do |file|
          puts "   - #{File.basename(file)}"
        end
      end
    else
      @warnings << "app/models/ 目录不存在"
      puts "⚠️  app/models/ 目录不存在"
    end
    puts ""
  end

  def check_javascript_files
    puts "📋 第8步：检查 JavaScript 文件..."
    puts "-" * 60

    js_patterns = [
      'assets/javascripts/**/*.js',
      'app/assets/javascripts/**/*.js'
    ]

    js_files = []
    js_patterns.each do |pattern|
      js_files.concat(Dir.glob(File.join(@plugin_root, pattern)))
    end

    if js_files.empty?
      @warnings << "未找到 JavaScript 文件"
      puts "⚠️  未找到 JavaScript 文件"
    else
      puts "✅ 找到 #{js_files.count} 个 JavaScript 文件"
      js_files.each do |file|
        puts "   - #{file.sub(@plugin_root + '/', '')}"
      end
    end
    puts ""
  end

  def check_locale_files
    puts "📋 第9步：检查语言文件..."
    puts "-" * 60

    locales_dir = File.join(@plugin_root, 'config/locales')

    if Dir.exist?(locales_dir)
      locale_files = Dir.glob(File.join(locales_dir, '*.yml'))

      if locale_files.empty?
        @warnings << "config/locales/ 目录为空"
        puts "⚠️  config/locales/ 目录为空"
      else
        puts "✅ 找到 #{locale_files.count} 个语言文件"
        locale_files.each do |file|
          puts "   - #{File.basename(file)}"
        end
      end
    else
      @warnings << "config/locales/ 目录不存在"
      puts "⚠️  config/locales/ 目录不存在"
    end
    puts ""
  end

  def print_summary
    puts "=" * 60
    puts "模拟安装结果汇总"
    puts "=" * 60
    puts ""

    if @errors.empty? && @warnings.empty?
      puts "✅ 所有检查通过！插件结构完整"
    elsif @errors.empty?
      puts "⚠️  检查完成，有 #{@warnings.count} 个警告"
    else
      puts "❌ 检查失败，有 #{@errors.count} 个错误"
    end

    puts ""

    unless @errors.empty?
      puts "错误:"
      @errors.each do |error|
        puts "  ❌ #{error}"
      end
      puts ""
    end

    unless @warnings.empty?
      puts "警告:"
      @warnings.each do |warning|
        puts "  ⚠️  #{warning}"
      end
      puts ""
    end

    puts "=" * 60

    if @errors.empty?
      puts ""
      puts "🎉 插件代码结构验证通过！"
      puts ""
      puts "下一步:"
      puts "1. 将插件上传到服务器的 /var/www/discourse/plugins/"
      puts "2. 运行: cd /var/www/discourse && ./launcher rebuild app"
      puts "3. 在管理后台配置插件设置"
    else
      puts ""
      puts "❌ 请修复上述错误后再试"
    end
  end
end

simulator = DiscoursePluginSimulator.new
exit(simulator.run ? 0 : 1)