# frozen_string_literal: true

class AddShowIfToSurveyFields < ActiveRecord::Migration[8.1]
  def change
    add_column :survey_fields, :show_if, :string, limit: 100, if_not_exists: true
  end
end
