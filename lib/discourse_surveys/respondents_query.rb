# frozen_string_literal: true

module DiscourseSurveys
  # Finds the users who answered a survey, newest first.
  #
  # `filters` is a JSON object keyed by field id. Each condition is one of:
  #   { "values": ["12", "none"] }   any of these choices; "none" means no answer
  #   { "min": 1, "max": 5 }         number between, either side can be null
  #   { "contains": "text" }
  #   { "answered": true }           or false
  class RespondentsQuery
    NO_ANSWER = "none"

    def initialize(survey, respondent: nil, filters: nil)
      @fields = survey.survey_fields.index_by { |field| field.id.to_s }
      @all = SurveyResponse.joins(:user).where(survey_field_id: @fields.values.map(&:id))
      @matching = @all

      filter_by_respondent(respondent) if respondent.present?
      parse(filters).each { |field_id, condition| filter_by_answer(field_id, condition) }
    end

    def total_count
      @all.distinct.count(:user_id)
    end

    def matching_count
      @matching.distinct.count(:user_id)
    end

    # Returns { user_id => submitted_at }.
    def submissions(limit: nil, offset: nil)
      @matching
        .group(:user_id)
        .order("MIN(survey_responses.created_at) DESC, survey_responses.user_id DESC")
        .limit(limit)
        .offset(offset)
        .minimum(:created_at)
    end

    private

    def parse(filters)
      return {} if filters.blank?
      invalid! if !filters.is_a?(String)

      parsed = JSON.parse(filters)
      invalid! if !parsed.is_a?(Hash) || !parsed.values.all?(Hash)
      parsed.transform_values(&:symbolize_keys)
    rescue JSON::ParserError
      invalid!
    end

    def filter_by_respondent(term)
      raise Discourse::InvalidParameters.new(:respondent) if !term.is_a?(String)

      columns = ["users.username"]
      columns << "users.name" if SiteSetting.enable_names
      @matching =
        @matching.where(
          columns.map { |column| "#{column} ILIKE :term" }.join(" OR "),
          term: like(term.strip),
        )
    end

    def filter_by_answer(field_id, condition)
      field = @fields[field_id] || invalid!
      answers = SurveyResponse.where(survey_field_id: field.id)

      case condition
      in values: Array => values if values.present? && values.all?(String)
        filter_by_values(field, answers, values)
      in contains: String => text if text.present?
        keep_users(answers.where("value ILIKE ?", like(text)))
      in answered: true
        keep_users(answered(answers))
      in answered: false
        @matching = without_answer(answers)
      in { min:, max: } if field.is_number? && [min, max].any? && [min, max].compact.all?(Integer)
        filter_by_range(answers, min, max)
      else
        invalid!
      end
    end

    def filter_by_values(field, answers, values)
      choices = values - [NO_ANSWER]

      if field.has_options?
        option_ids = field.survey_field_options.map { |option| option.id.to_s }
        invalid! if (choices - option_ids).present?
        chosen = answers.where(survey_field_option_id: choices)
      else
        chosen = answers.where(value: choices)
      end

      with_choice = @matching.where(user_id: chosen.select(:user_id))
      @matching = values.include?(NO_ANSWER) ? with_choice.or(without_answer(answers)) : with_choice
    end

    def filter_by_range(answers, min, max)
      number = "CASE WHEN value ~ '^-?[0-9]+$' THEN value::numeric END"
      answers = answers.where("#{number} >= :min", min:) if min
      answers = answers.where("#{number} <= :max", max:) if max
      keep_users(answers)
    end

    def keep_users(answers)
      @matching = @matching.where(user_id: answers.select(:user_id))
    end

    def without_answer(answers)
      @matching.where.not(user_id: answered(answers).select(:user_id))
    end

    # Skipped optional questions can be stored as blank values.
    def answered(answers)
      answers.where("survey_field_option_id IS NOT NULL OR value ~ '[^[:space:]]'")
    end

    def like(term)
      "%#{ActiveRecord::Base.sanitize_sql_like(term)}%"
    end

    def invalid!
      raise Discourse::InvalidParameters.new(:filters)
    end
  end
end
