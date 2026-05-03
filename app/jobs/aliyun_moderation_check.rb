# frozen_string_literal: true

module Jobs
  class AliyunModerationCheck < ::Jobs::Base
    sidekiq_options queue: "low"

    def execute(args)
      post_id = args[:post_id]
      is_edit = args[:is_edit] == true

      post = Post.find_by(id: post_id)
      return unless post
      return unless post.topic
      return if post.topic.privately_message?
      return if post.trashed?
      return if post.post_type != Post.types[:regular]

      @service = DiscourseAliyunModeration::ModerationService.new(post)

      result = is_edit ? @service.check_edit : @service.check_post

      return if result[:skipped]

      handle_result(result, post)
    end

    private

    def handle_result(result, post)
      case result[:action]
      when :flag
        flag_post(post, result)
      when :queue
        queue_post(post, result)
      when :block
        block_post(post, result)
      when :warn
        log_warning(post, result)
      when :pass
        Rails.logger.info("[DiscourseAliyunModeration] Post #{post.id} passed moderation")
      else
        Rails.logger.warn("[DiscourseAliyunModeration] Unknown action: #{result[:action]}")
      end
    end

    def flag_post(post, result)
      return if post.hidden || post.deleted_flag_count > 0

      PostAction.create!(
        post_id: post.id,
        user_id: DiscourseAliyunModeration::SYSTEM_USER_ID,
        post_action_type_id: PostActionType.types[:offensive],
        staff_alert_only: true
      )

      post.hide!(Post.hidden_reasons[:flagged])

      if SiteSetting.aliyun_review_after_flag
        reviewable = create_reviewable(post, result)
        reviewable.perform(DiscourseAliyunModeration::SYSTEM_USER_ID, :confirm)
      end

      Rails.logger.info("[DiscourseAliyunModeration] Post #{post.id} flagged for review. Violations: #{result[:violations]}")
    end

    def queue_post(post, result)
      post.hide!(Post.hidden_reasons[:flagged])

      reviewable = create_reviewable(post, result)

      Rails.logger.info("[DiscourseAliyunModeration] Post #{post.id} queued for review. Violations: #{result[:violations]}")
    end

    def block_post(post, result)
      post.trash!(DiscourseAliyunModeration::SYSTEM_USER_ID)

      if (user = post.user)
        SystemMessage.create_from_system_user(
          user,
          :aliyun_moderation_blocked,
          violation_message: result[:message] || SiteSetting.aliyun_block_message,
          post_content: post.raw.to_s[0..500],
          violations: result[:violations].map { |v| "#{v[:type]}: #{v[:label]} (#{v[:confidence]})" }.join("; ")
        )
      end

      Rails.logger.info("[DiscourseAliyunModeration] Post #{post.id} blocked. Violations: #{result[:violations]}")
    end

    def log_warning(post, result)
      Rails.logger.warn("[DiscourseAliyunModeration] Post #{post.id} flagged as potentially violating. Violations: #{result[:violations]}")

      if SiteSetting.aliyun_log_api_calls
        StaffLog.create!(
          subject: :aliyun_moderation_warning,
          details: {
            post_id: post.id,
            user_id: post.user_id,
            violations: result[:violations],
            message: result[:message]
          }
        )
      end
    end

    def create_reviewable(post, result)
      Reviewable.create!(
        target: post,
        topic: post.topic,
        created_by: DiscourseAliyunModeration::SYSTEM_USER_ID,
        reviewable_by_moderator: true,
        type: "ReviewablePost",
        potential_spam: true,
        reason: "aliyun_moderation",
        metadata: {
          aliyun_violations: result[:violations],
          aliyun_message: result[:message]
        }
      )
    end
  end
end