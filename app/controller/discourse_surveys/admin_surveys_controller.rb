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
        Survey.includes({ post: :topic }, :survey_fields).find_by(id: params[:id]) ||
          raise(Discourse::NotFound)
      page = page_param

      all_responses = SurveyResponse.where(survey_field_id: survey.survey_fields.map(&:id))
      total_count = all_responses.distinct.count(:user_id)

      result = {
        survey:
          serialize_data(
            survey,
            AdminSurveyListSerializer,
            root: false,
            response_counts: {
              survey.id => total_count,
            },
          ),
        responses:
          serialize_data(
            respondents_page(survey, all_responses, page),
            AdminSurveyResponseSerializer,
          ),
      }

      if (page + 1) * PAGE_SIZE < total_count
        result[
          :load_more_responses
        ] = "#{Discourse.base_path}/admin/plugins/discourse-surveys/surveys/#{survey.id}/responses?page=#{page + 1}"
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

    def page_param
      [params[:page].to_i, 0].max
    end

    def respondents_page(survey, all_responses, page)
      submitted_at_by_user_id =
        all_responses
          .group(:user_id)
          .order("MIN(survey_responses.created_at) DESC, survey_responses.user_id DESC")
          .limit(PAGE_SIZE)
          .offset(page * PAGE_SIZE)
          .minimum(:created_at)

      user_ids = submitted_at_by_user_id.keys
      users = User.where(id: user_ids).index_by(&:id)
      responses =
        all_responses
          .where(user_id: user_ids)
          .includes(:survey_field_option)
          .order(:id)
          .group_by { |response| [response.user_id, response.survey_field_id] }

      submitted_at_by_user_id.filter_map do |user_id, submitted_at|
        next unless user = users[user_id]

        answers = survey.survey_fields.map { |field| [field, responses[[user_id, field.id]] || []] }
        Respondent.new(user, submitted_at, answers)
      end
    end
  end
end
