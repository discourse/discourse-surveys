# frozen_string_literal: true

class AdminSurveyResponseSerializer < BasicUserSerializer
  attributes :submitted_at, :answers

  # Keyed by field id: an array of option ids, or the submitted value.
  def answers
    @options[:answers][object.id]
      .group_by(&:survey_field_id)
      .transform_values do |responses|
        responses.filter_map(&:survey_field_option_id).presence || responses.first.value
      end
  end
end
