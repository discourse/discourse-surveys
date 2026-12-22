# frozen_string_literal: true

class AdminSurveyResponseSerializer < ApplicationSerializer
  attributes :submitted_at, :answers

  has_one :user, serializer: BasicUserSerializer, embed: :objects

  def answers
    object.answers.map do |field, responses|
      {
        question: field.question,
        type: SurveyField.response_type[field.response_type],
        options: responses.filter_map { |response| response.survey_field_option&.html },
        value: responses.first&.value,
      }
    end
  end
end
