# frozen_string_literal: true

module DiscourseSurveys
  class AdminSurveysController < ::Admin::AdminController
    requires_plugin PLUGIN_NAME

    PAGE_SIZE = 50

    Respondent = Struct.new(:user, :submitted_at, :answers) { include ActiveModel::Serialization }

    skip_before_action :check_xhr, only: [:export_csv]

    def index
      page = page_param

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
          .joins(:survey_field, :user)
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

      page = page_param
      query = respondents_query(survey)
      matching_count = query.matching_count

      result = {
        survey:
          serialize_data(
            survey,
            AdminSurveyListSerializer,
            root: false,
            response_counts: {
              survey.id => query.total_count,
            },
          ),
        fields: serialize_data(survey.survey_fields, AdminSurveyFieldSerializer),
        responses:
          serialize_data(respondents_page(survey, query, page), AdminSurveyResponseSerializer),
        matching_count: matching_count,
      }

      if (page + 1) * PAGE_SIZE < matching_count
        next_page = { page: page + 1, **filter_params }.to_query
        result[
          :load_more_responses
        ] = "#{Discourse.base_path}/admin/plugins/discourse-surveys/surveys/#{survey.id}/responses?#{next_page}"
      end

      render_json_dump(result)
    end

    def export_csv
      survey = Survey.find_by(id: params[:id])
      raise Discourse::NotFound unless survey

      csv_data = CsvExporter.new(survey, respondents_query(survey)).export
      filename = "survey-#{survey.id}-#{survey.name}-#{Date.today}.csv"

      send_data csv_data,
                filename: filename,
                type: "text/csv; charset=utf-8",
                disposition: "attachment"
    end

    private

    def page_param
      [params[:page].to_i, 0].max
    end

    def filter_params
      { respondent: params[:respondent], filters: params[:filters] }.compact_blank
    end

    def respondents_query(survey)
      RespondentsQuery.new(survey, **filter_params)
    end

    def respondents_page(survey, query, page)
      submissions = query.submissions(limit: PAGE_SIZE, offset: page * PAGE_SIZE)
      users = User.where(id: submissions.keys).index_by(&:id)
      responses =
        SurveyResponse
          .where(survey_field_id: survey.survey_fields.map(&:id), user_id: submissions.keys)
          .order(:survey_field_option_id)
          .group_by(&:user_id)

      submissions.map do |user_id, submitted_at|
        Respondent.new(users[user_id], submitted_at, responses[user_id])
      end
    end
  end
end
