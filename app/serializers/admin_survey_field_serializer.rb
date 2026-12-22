# frozen_string_literal: true

class AdminSurveyFieldSerializer < ApplicationSerializer
  attributes :id, :question, :question_text, :type, :options

  def question_text
    Nokogiri::HTML5.fragment(object.question).text.squish
  end

  def type
    SurveyField.response_type[object.response_type]
  end

  def options
    object.survey_field_options.map { |option| { id: option.id, html: option.html } }
  end
end
