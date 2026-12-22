# frozen_string_literal: true

module DiscourseSurveys
  class AdminSurveysController < ::Admin::AdminController
    requires_plugin PLUGIN_NAME

    PAGE_SIZE = 50

    skip_before_action :check_xhr, only: [:export_csv]

    def index
      page = params[:page].to_i
      page = 0 if page < 0

      base_scope =
        Survey
          .includes({ post: :topic }, survey_fields: :survey_field_options)
          .joins(:post)
          .where(posts: { deleted_at: nil })
          .order(created_at: :desc)

      total_count = base_scope.count
      surveys = base_scope.limit(PAGE_SIZE).offset(page * PAGE_SIZE)

      response_counts =
        SurveyResponse
          .joins(:survey_field)
          .where(survey_fields: { survey_id: surveys.map(&:id) })
          .group("survey_fields.survey_id")
          .distinct
          .count(:user_id)

      result = {
        surveys:
          serialize_data(surveys, AdminSurveyListSerializer, response_counts: response_counts),
        total_rows_surveys: total_count,
      }

      if (page + 1) * PAGE_SIZE < total_count
        result[
          :load_more_surveys
        ] = "#{Discourse.base_path}/admin/plugins/discourse-surveys/surveys?page=#{page + 1}"
      end

      render_json_dump(result)
    end

    def responses
      survey =
        Survey.includes({ post: :topic }, survey_fields: :survey_field_options).find_by(
          id: params[:id],
        )
      raise Discourse::NotFound if !survey

      page = [params[:page].to_i, 0].max
      respondents = respondents_to(survey)
      matching = filter_respondents(respondents, survey)
      matching_count = matching.count(:id)
      users = matching.limit(PAGE_SIZE).offset(page * PAGE_SIZE).to_a
      answers =
        SurveyResponse
          .where(survey_field: survey.survey_fields, user_id: users.map(&:id))
          .order(:survey_field_option_id)
          .group_by(&:user_id)

      result = {
        survey:
          serialize_data(
            survey,
            AdminSurveyListSerializer,
            root: false,
            response_counts: {
              survey.id => respondents.count(:id),
            },
          ),
        fields: serialize_data(survey.survey_fields, AdminSurveyFieldSerializer),
        responses: serialize_data(users, AdminSurveyResponseSerializer, answers: answers),
        matching_count: matching_count,
      }

      if (page + 1) * PAGE_SIZE < matching_count
        next_page = request.query_parameters.merge(page: page + 1).to_query
        result[
          :load_more_responses
        ] = "#{Discourse.base_path}/admin/plugins/discourse-surveys/surveys/#{survey.id}/responses?#{next_page}"
      end

      render_json_dump(result)
    end

    def export_csv
      survey = Survey.find_by(id: params[:id])
      raise Discourse::NotFound unless survey

      csv_data = CsvExporter.new(survey).export
      filename = "survey-#{survey.id}-#{survey.name}-#{Date.today}.csv"

      send_data csv_data,
                filename: filename,
                type: "text/csv; charset=utf-8",
                disposition: "attachment"
    end

    private

    def respondents_to(survey)
      submissions =
        SurveyResponse
          .where(survey_field: survey.survey_fields)
          .group(:user_id)
          .select(:user_id, "MIN(created_at) AS submitted_at")

      User
        .joins("JOIN (#{submissions.to_sql}) submissions ON submissions.user_id = users.id")
        .select("users.*", "submissions.submitted_at")
        .order("submissions.submitted_at DESC, users.id DESC")
    end

    def filter_respondents(respondents, survey)
      username = params[:username].to_s
      respondents = respondents.filter_by_username(username) if username.present?

      survey.survey_fields.each do |field|
        answer = params["question_#{field.id}"].to_s
        next if answer.blank?

        chosen =
          SurveyResponse.where(survey_field: field).where(
            "COALESCE(survey_field_option_id::text, value) = ?",
            answer,
          )
        respondents = respondents.where(id: chosen.select(:user_id))
      end

      respondents
    end
  end
end
