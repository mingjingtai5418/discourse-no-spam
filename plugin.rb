# frozen_string_literal: true

name "discourse-aliyun-moderation"
version "1.0.0"
engine_name "discourse_aliyun_moderation"

once :after_initialize do
  module ::DiscourseAliyunModeration
    PLUGIN_NAME = "discourse-aliyun-moderation"
    SYSTEM_USER_ID = -1

    class Engine < ::Rails::Engine
      engine_name PLUGIN_NAME
      isolate_namespace DiscourseAliyunModeration
    end
  end

  require_dependency "application_controller"

  class DiscourseAliyunModeration::AliyunModerationController < ::ApplicationController
    requires_plugin PLUGIN_NAME

    skip_before_action :verify_authenticity_token, only: [:webhook]

    def webhook
      render json: { status: "ok" }
    end
  end

  Discourse::Application.routes.append do
    mount ::DiscourseAliyunModeration::Engine, at: "/aliyun-moderation"
  end
end

after_initialize do
  require_dependency "post"

  module ::DiscourseAliyunModeration
    module PostExtensions
      def self.prepended(base)
        base.class_eval do
          after_create :queue_aliyun_moderation_check
          after_save :queue_aliyun_moderation_edit_check, if: :should_check_aliyun_on_edit?
        end

        base.define_method(:should_check_aliyun_on_edit?) do
          return false unless SiteSetting.aliyun_moderation_enabled
          return false unless SiteSetting.aliyun_check_on_edit
          return false if !(saved_changes.keys & %w[raw cooked title]).any?

          prev = saved_changes["cooked"] || saved_changes["raw"]
          curr = public_send(cooked.present? ? :cooked : :raw)

          prev.to_s.strip.empty? && !curr.to_s.strip.empty?
        end

        base.define_method(:queue_aliyun_moderation_check) do
          return unless SiteSetting.aliyun_moderation_enabled
          return if self.post_type != Post.types[:regular]
          return if self.topic&.privately_message?

          Jobs.enqueue(:aliyun_moderation_check, post_id: self.id)
        end

        base.define_method(:queue_aliyun_moderation_edit_check) do
          Jobs.enqueue(:aliyun_moderation_check, post_id: self.id, is_edit: true)
        end
      end
    end

    unless Post.ancestors.include?(PostExtensions)
      Post.prepend(PostExtensions)
    end
  end
end