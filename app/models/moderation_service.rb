# frozen_string_literal: true

module DiscourseAliyunModeration
  class ModerationService
    THRESHOLDS = {
      porn: -> { SiteSetting.aliyun_threshold_porn },
      terrorism: -> { SiteSetting.aliyun_threshold_terrorism },
      political: -> { SiteSetting.aliyun_threshold_political },
      ad: -> { SiteSetting.aliyun_threshold_ad },
      contraband: -> { SiteSetting.aliyun_threshold_contraband }
    }.freeze

    VIOLATION_LABELS = {
      porn: ["porn", "sexy", "adult"],
      terrorism: ["terror", "violence", "massacre"],
      political: ["politics", "propaganda"],
      ad: ["ad", "advertising", "marketing"],
      contraband: ["contraband", "illegal"]
    }.freeze

    def initialize(post)
      @post = post
      @client = AliyunClient.new
    end

    def check_post
      return { skipped: true, reason: "plugin_disabled" } unless SiteSetting.aliyun_moderation_enabled
      return { skipped: true, reason: "exempt_user" } if user_exempt?

      content = build_content_for_moderation
      return { skipped: true, reason: "no_content" } if content[:text].blank? && content[:images].blank?

      delay_check

      results = check_content(content)

      process_results(results)
    end

    def check_edit
      check_post
    end

    private

    def user_exempt?
      return false if SiteSetting.aliyun_exempt_trust_level.blank?

      min_trust_level = SiteSetting.aliyun_exempt_trust_level.to_i
      return false if min_trust_level > 0 && @post.user&.trust_level&.>=?(min_trust_level)

      return true if exempt_group?

      false
    end

    def exempt_group?
      return false if SiteSetting.aliyun_exempt_groups.blank?

      exempt_groups = SiteSetting.aliyun_exempt_groups.split(",").map(&:to_i)
      return false if exempt_groups.empty?

      @post.user&.groups&.pluck(:id)&.any? { |gid| exempt_groups.include?(gid) }
    end

    def build_content_for_moderation
      text = @post.raw.to_s.strip
      images = extract_image_urls

      { text: text, images: images }
    end

    def extract_image_urls
      return [] unless @post.cooked

      img_sources = []

      @post.cooked.scan(/<img[^>]+src=["']([^"']+)["'][^>]*>/i) do |match|
        img_sources << match[0] if match[0] && valid_image_url?(match[0])
      end

      @post.cooked.scan(/https?:\/\/[^\s<>"']+\.(?:jpg|jpeg|png|gif|webp)/i) do |match|
        img_sources << match if valid_image_url?(match)
      end

      img_sources.uniq
    end

    def valid_image_url?(url)
      return false if url.blank?
      return false if url.start_with?("//")
      return false if url.include?("avatar") && !url.include?("post")

      uri = URI.parse(url)
      uri.scheme.in?(["http", "https"]) && uri.host.present?
    rescue URI::Error
      false
    end

    def delay_check
      delay = SiteSetting.aliyun_moderation_delay
      return if delay.to_i <= 0

      sleep(delay.to_i)
    end

    def check_content(content)
      results = { text: nil, images: [] }

      if content[:text].present?
        results[:text] = @client.moderate_text(content[:text])
      end

      if content[:images].any?
        content[:images].each do |image_url|
          result = @client.moderate_image(image_url)
          results[:images] << { url: image_url, result: result }
        end
      end

      results
    end

    def process_results(results)
      return { action: :pass, reason: "no_violation" } if results[:text].blank? && results[:images].blank?

      violations = detect_violations(results)

      return { action: :pass, reason: "no_violation" } if violations.empty?

      action = SiteSetting.aliyun_action_on_violation.to_sym

      {
        action: action,
        violations: violations,
        message: build_violation_message(violations)
      }
    end

    def detect_violations(results)
      violations = []

      if results[:text] && results[:text][:success]
        text_violations = analyze_text_result(results[:text][:data])
        violations.concat(text_violations)
      end

      if results[:images].any?
        results[:images].each do |img_result|
          next unless img_result[:result] && img_result[:result][:success]

          img_violations = analyze_image_result(img_result[:result][:data], img_result[:url])
          violations.concat(img_violations)
        end
      end

      violations
    end

    def analyze_text_result(data)
      violations = []

      return violations unless data.is_a?(Hash)

      task_results = data["results"] || [data]

      task_results.each do |task|
        next unless task.is_a?(Hash)

        scene_results = task["sceneResults"] || [task]

        scene_results.each do |scene|
          next unless scene.is_a?(Hash)

          label = scene["label"]&.downcase || ""
          confidence = (scene["confidence"] || 0).to_f

          THRESHOLDS.each do |type, threshold_proc|
            threshold = threshold_proc.call
            labels = VIOLATION_LABELS[type]

            if labels.any? { |l| label.include?(l) } && confidence >= threshold
              violations << {
                type: type,
                label: label,
                confidence: confidence,
                threshold: threshold,
                source: "text"
              }
            end
          end
        end
      end

      violations
    end

    def analyze_image_result(data, image_url)
      violations = []

      return violations unless data.is_a?(Hash)

      task_results = data["results"] || [data]

      task_results.each do |task|
        next unless task.is_a?(Hash)

        scene_results = task["sceneResults"] || [task]

        scene_results.each do |scene|
          next unless scene.is_a?(Hash)

          label = scene["label"]&.downcase || ""
          confidence = (scene["confidence"] || 0).to_f

          THRESHOLDS.each do |type, threshold_proc|
            threshold = threshold_proc.call
            labels = VIOLATION_LABELS[type]

            if labels.any? { |l| label.include?(l) } && confidence >= threshold
              violations << {
                type: type,
                label: label,
                confidence: confidence,
                threshold: threshold,
                source: "image",
                image_url: image_url
              }
            end
          end
        end
      end

      violations
    end

    def build_violation_message(violations)
      return nil unless violations.any?

      violation_types = violations.map { |v| "#{v[:type]}(#{v[:label]})" }.join(", ")

      I18n.t(
        "aliyun_moderation.violation_message",
        types: violation_types,
        default: "内容审核未通过：检测到可能的违规内容 (#{violation_types})"
      )
    end
  end
end