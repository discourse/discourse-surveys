# frozen_string_literal: true

class AdminSurveyFieldSerializer < ApplicationSerializer
  attributes :id, :type, :question, :question_text, :options

  def type
    SurveyField.response_type[object.response_type]
  end

  def question_text
    plain_text(object.question)
  end

  def options
    object.survey_field_options.map do |option|
      { id: option.id, html: option.html, text: plain_text(option.html) }
    end
  end

  private

  def plain_text(html)
    PrettyText.excerpt(html, 100, strip_links: true, text_entities: true, remap_emoji: true)
  end
end
