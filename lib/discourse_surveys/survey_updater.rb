# frozen_string_literal: true

module DiscourseSurveys
  class SurveyUpdater
    def self.update(post, surveys)
      return false if post.blank?

      Survey.transaction(requires_new: true) do
        record = Survey.lock.find_by(post_id: post.id)
        return false unless record
        survey = surveys["survey"]

        if survey.blank?
          record.update!(post_id: nil)
          post.custom_fields.delete(HAS_SURVEYS)
        else
          record.update!(
            name: survey["name"].presence || "survey",
            visibility:
              (
                if survey["public"] == "true"
                  Survey.visibility[:everyone]
                else
                  Survey.visibility[:secret]
                end
              ),
            active: survey["active"].presence || true,
            title: survey["title"].presence,
          )
          update_fields(record, survey["fields"])
          post.custom_fields[HAS_SURVEYS] = true
        end
        post.save_custom_fields(true)
      end
    end

    def self.update_fields(survey, fields)
      existing = survey.survey_fields.includes(:survey_field_options).index_by(&:digest)
      unmatched = fields.reject { |field| existing.key?(field["field-id"]) }
      removed = existing.except(*fields.map { |field| field["field-id"] })

      # Adding a key to an existing question changes its digest.
      legacy = removed.values.select { |field| field.question_key.nil? }.index_by(&:question)
      unmatched.delete_if do |field|
        next false unless field["key"] && (previous = legacy[field["question"]])

        existing[field["field-id"]] = removed.delete(previous.digest)
      end

      # A single unkeyed wording correction is unambiguous only in the same position.
      if removed.one? && unmatched.one?
        previous = removed.values.first
        replacement = unmatched.first
        if previous.question_key.nil? && replacement["key"].nil? &&
             previous.position == replacement["position"]
          removed.clear
          existing[replacement["field-id"]] = previous
        end
      end

      answered = survey.survey_responses.exists?
      if answered &&
           (
             removed.any? ||
               fields.any? do |field|
                 (previous = existing[field["field-id"]]) && incompatible?(previous, field)
               end
           )
        raise StandardError, I18n.t("survey.cannot_edit")
      end
      removed.each_value(&:destroy!)

      fields.each do |field|
        previous = existing[field["field-id"]]
        if previous && incompatible?(previous, field)
          previous.destroy!
          previous = nil
        end
        Helper.save_field!(survey, field, previous)
      end
    end

    def self.incompatible?(previous, field)
      previous.response_type != SurveyField.response_type[field["type"].to_sym] ||
        previous.survey_field_options.map(&:digest) !=
          Array(field["options"]).map { |option| option["id"] }
    end

    private_class_method :update_fields, :incompatible?
  end
end
