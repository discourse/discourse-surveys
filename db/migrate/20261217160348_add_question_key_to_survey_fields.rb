# frozen_string_literal: true

class AddQuestionKeyToSurveyFields < ActiveRecord::Migration[8.1]
  def change
    add_column :survey_fields, :question_key, :string, limit: 64, if_not_exists: true
  end
end
