import { apiInitializer } from "discourse/lib/api";
import { popupAlertWidget } from "discourse/widgets/alert";
import { h } from "virtual-dom";

export default apiInitializer("1.0.0", (api) => {
  const currentUser = api.getCurrentUser();
  if (!currentUser) return;

  if (!settings.aliyun_moderation_enabled) return;
  if (settings.aliyun_action_on_violation !== "warn") return;

  api.onPageNoticed(() => {
    const composerInput = document.querySelector(".composer-controls");
    if (!composerInput) return;
  });

  api.modifyClass("component:composer-editor", {
    pluginId: "discourse-aliyun-moderation",

    didInsertElement() {
      this._super(...arguments);
      this.appEvents.on(
        "composer:send-before",
        this.handleAliyunWarning.bind(this)
      );
    },

    handleAliyunWarning() {
      const raw = this.get("composerModel.raw");
      if (!raw || raw.trim().length === 0) return;

      const warningMessage = settings.aliyun_warn_message || I18n.t(
        "aliyun_moderation.violation_message",
        { types: "potentially violating content" }
      );

      return new Promise((resolve, reject) => {
        bootbox.confirm({
          title: I18n.t("aliyun_moderation.warning_title") || "内容审核警告",
          message: warningMessage,
          buttons: {
            cancel: {
              label: I18n.t("composer.cancel") || "取消",
              className: "btn-primary",
            },
            confirm: {
              label: I18n.t("composer.send_anyway") || "仍然发送",
              className: "btn-danger",
            },
          },
          callback: (confirmed) => {
            if (confirmed) {
              resolve();
            } else {
              reject();
            }
          },
        });
      });
    },
  });

  api.receiveWidgetEvent("aliyun-moderation-warning-show", (data) => {
    const message = data.message || settings.aliyun_warn_message;
    const postNumber = data.post_number;

    if (postNumber) {
      const postElement = document.querySelector(
        `.post[data-post-number="${postNumber}"]`
      );
      if (postElement) {
        postElement.style.border = "2px solid #f0ad4e";
        postElement.dataset.aliyunFlagged = "true";
      }
    }
  });

  api.addPosterIcon((cfs) => {
    if (!settings.aliyun_moderation_enabled) return;

    return cfs.map((cf) => {
      cf.icon = "shield-alt";
      cf.className = "aliyun-moderation-icon";
      cf.title = I18n.t("aliyun_moderation.moderated_by_aliyun") ||
        "此内容已通过阿里云内容审核";
      return cf;
    });
  });
});