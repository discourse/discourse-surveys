# frozen_string_literal: true

module DiscourseSurveys
  class SurveyValidator
    MIN_VALUE = -2_147_483_648
    MAX_VALUE = 2_147_483_647

    def initialize(post)
      @post = post
    end

    def validate_surveys
      surveys = {}
      survey_count = 0

      DiscourseSurveys::Helper
        .extract(@post.raw, @post.topic_id, @post.user_id)
        .each do |survey|
          return false unless unique_questions?(survey)
          return false unless any_blank_questions?(survey)
          return false unless valid_number_ranges?(survey)
          return false unless valid_keys?(survey)
          return false unless valid_conditions?(survey)
          surveys["survey"] = survey
          survey_count += 1
        end

      if survey_count > 1
        @post.errors.add(:base, I18n.t("survey.max_one_survey_per_post"))
        return false
      end

      surveys
    end

    private

    def unique_questions?(survey)
      if survey["fields"].map { |f| f["question"] }.uniq.size != survey["fields"].size
        @post.errors.add(:base, I18n.t("survey.survey_must_have_different_questions"))
        return false
      end

      true
    end

    def any_blank_questions?(survey)
      if survey["fields"].any? { |f| f["question"].blank? }
        @post.errors.add(:base, I18n.t("survey.survey_must_not_have_any_empty_questions"))
        return false
      end

      true
    end

    def valid_keys?(survey)
      keys = survey["fields"].filter_map { |field| field["key"] }
      if keys.uniq.size == keys.size &&
           keys.all? { |key| /\A[a-zA-Z][a-zA-Z0-9_-]{0,63}\z/.match?(key) }
        return true
      end

      @post.errors.add(:base, I18n.t("survey.invalid_key"))
      false
    end

    def valid_conditions?(survey)
      ranges = {}
      survey["fields"].each do |field|
        if field["show-if"] && !valid_condition?(field["show-if"], ranges)
          @post.errors.add(:base, I18n.t("survey.invalid_condition", question: field["question"]))
          return false
        end

        next if field["key"].blank?

        case field["type"]
        when "star"
          ranges[field["key"]] = SurveyField::STAR_MIN..SurveyField::STAR_MAX
        when "number"
          min = (field["min"].presence || SurveyField::DEFAULT_NUMBER_MIN).to_i
          max = (field["max"].presence || SurveyField::DEFAULT_NUMBER_MAX).to_i
          ranges[field["key"]] = min..max
        end
      end
      true
    end

    def valid_condition?(condition, ranges)
      match = /\A([^:]+):([^:]+):(-?\d{1,10})\z/.match(condition)
      return false unless match

      key, operator, value = match.captures
      return false unless SurveyField::SHOW_IF_OPERATORS.key?(operator)
      range = ranges[key]
      threshold = value.to_i
      return false unless range&.cover?(threshold)
      return false if operator == "lt" && threshold == range.begin
      return false if operator == "gt" && threshold == range.end

      true
    end

    def valid_number_ranges?(survey)
      survey["fields"].each do |field|
        next if field["type"] != "number" || valid_number_range?(field)

        @post.errors.add(
          :base,
          I18n.t("survey.invalid_number_bounds", min: MIN_VALUE, max: MAX_VALUE),
        )
        return false
      end

      true
    end

    def valid_number_range?(field)
      min = field["min"].presence
      max = field["max"].presence

      return false if min && min !~ /\A-?\d+\z/
      return false if max && max !~ /\A-?\d+\z/

      min = (min || SurveyField::DEFAULT_NUMBER_MIN).to_i
      max = (max || SurveyField::DEFAULT_NUMBER_MAX).to_i

      MIN_VALUE <= min && min <= max && max <= MAX_VALUE
    end
  end
end
