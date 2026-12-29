# frozen_string_literal: true

module DiscourseSurveys
  PLUGIN_NAME = "discourse-surveys".freeze
  HAS_SURVEYS = "has_surveys"
  DEFAULT_SURVEY_NAME = "survey"
  DATA_PREFIX = "data-survey-"

  def self.can_create?(user)
    user.present? && (user.admin? || user.in_any_groups?(SiteSetting.surveys_allowed_groups_map))
  end

  class Engine < ::Rails::Engine
    engine_name PLUGIN_NAME
    isolate_namespace DiscourseSurveys

    config.after_initialize do
      Discourse::Application.routes.append { mount ::DiscourseSurveys::Engine, at: "/" }
    end
  end
end
