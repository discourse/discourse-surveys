# frozen_string_literal: true

require "cgi"

if defined?(DiscourseWorkflows)
  module DiscourseWorkflows
    module Nodes
      module SurveySubmitted
        class V1 < NodeType
          BASE_PROPERTIES = {
            "survey_id" => {
              "type" => "integer",
            },
            "survey_name" => {
              "type" => "string",
            },
            "survey_title" => {
              "type" => %w[string null],
            },
            "post_id" => {
              "type" => "integer",
            },
            "topic_id" => {
              "type" => "integer",
            },
          }.freeze

          GENERIC_ANSWERS_SCHEMA = { "type" => "object", "additionalProperties" => true }.freeze

          FIELD_SCHEMAS = {
            star: {
              "type" => %w[integer null],
            },
            number: {
              "type" => %w[integer null],
            },
            checkbox: {
              "type" => "array",
              "items" => {
                "type" => "string",
              },
            },
          }.freeze
          TEXT_FIELD_SCHEMA = { "type" => %w[string null] }.freeze

          BASE_OUTPUT_SCHEMA =
            Schema.merge(
              Schema::USER_SCHEMA,
              Schema::ACTOR_SCHEMA,
              Schema::TOPIC_LIST_ITEM_SCHEMA,
              Schema.document(BASE_PROPERTIES.merge("answers" => GENERIC_ANSWERS_SCHEMA)),
            ).freeze

          description(
            name: "trigger:survey_submitted",
            version: "1.0",
            defaults: {
              icon: "square-check",
              color: "green",
            },
            group: "discourse_triggers",
            event: :survey_submitted,
            available: -> { SiteSetting.surveys_enabled },
            unavailable_reason_key: "discourse_workflows.node_unavailable.requires_surveys",
            output_contracts: [{ schema: BASE_OUTPUT_SCHEMA }],
            properties: {
              survey_id: {
                type: :integer,
                required: false,
                no_data_expression: true,
                type_options: {
                  load_options_method: "surveys",
                },
                ui: {
                  control: :combo_box,
                },
                control_options: {
                  value_property: "id",
                  name_property: "name",
                  filterable: true,
                  none: "discourse_workflows.survey_submitted.survey_id_placeholder",
                },
              },
              **TOPIC_SCOPE_FILTER_PROPERTIES,
            },
          )

          def self.load_options_context(context)
            case context.method_name
            when "surveys"
              ::Survey
                .includes(post: :topic)
                .joins(:post)
                .where(posts: { deleted_at: nil })
                .order(created_at: :desc)
                .filter_map do |survey|
                  label = survey_label(survey)
                  { id: survey.id, name: label } if context.matches_filter?(label)
                end
            end
          end

          def self.output_schemas(configuration = {}, input_schemas: [])
            survey_id = (configuration || {}).deep_stringify_keys["survey_id"]
            survey = ::Survey.includes(:survey_fields).find_by(id: survey_id) if survey_id.present?
            return [BASE_OUTPUT_SCHEMA] if !survey

            answer_properties =
              survey
                .survey_fields
                .each_with_object({}) do |field, properties|
                  next if field.question_key.blank?

                  type = ::SurveyField.response_type.key(field.response_type)
                  properties[field.question_key] = FIELD_SCHEMAS.fetch(type, TEXT_FIELD_SCHEMA)
                end

            answers_schema = {
              "type" => "object",
              "properties" => answer_properties,
              "additionalProperties" => true,
            }

            [
              Schema.merge(
                Schema::USER_SCHEMA,
                Schema::ACTOR_SCHEMA,
                Schema::TOPIC_LIST_ITEM_SCHEMA,
                Schema.document(BASE_PROPERTIES.merge("answers" => answers_schema)),
              ),
            ]
          end

          def self.survey_label(survey)
            base = plain_text(survey.title).presence || survey.name
            topic_title = survey.post&.topic&.title
            return base if topic_title.blank? || topic_title == base

            "#{base} (#{topic_title})"
          end

          def self.plain_text(html)
            return "" if html.blank?

            CGI.unescapeHTML(ActionController::Base.helpers.strip_tags(html)).strip
          end

          def initialize(survey, payload = {})
            super(parameters: {})
            @survey = survey
            @actor = payload[:acting_user]
          end

          def valid?
            @actor.present? && @survey.post&.topic.present? &&
              @actor.guardian.can_see_post?(@survey.post)
          end

          def matches?(trigger_ctx)
            survey_id = trigger_ctx.get_node_parameter("survey_id")
            return false if survey_id.present? && @survey.id != survey_id.to_i

            matches_topic_filters?(@survey.post.topic, trigger_ctx)
          end

          def output
            respondent = serialize_user(@actor)
            {
              survey_id: @survey.id,
              survey_name: @survey.name,
              survey_title: self.class.plain_text(@survey.title).presence,
              post_id: @survey.post_id,
              topic_id: @survey.post.topic_id,
              topic: serialize_topic_list_item(@survey.post.topic),
              user: respondent,
              actor: respondent,
              answers: serialize_answers,
            }
          end

          private

          def serialize_answers
            responses_by_field =
              @survey
                .survey_responses
                .where(user_id: @actor.id)
                .includes(:survey_field_option)
                .order(:survey_field_option_id)
                .group_by(&:survey_field_id)

            @survey
              .survey_fields
              .each_with_object({}) do |field, answers|
                next if field.question_key.blank?

                responses = responses_by_field[field.id] || []
                type = ::SurveyField.response_type.key(field.response_type)
                answers[field.question_key] = answer_value(type, responses)
              end
          end

          def answer_value(type, responses)
            raw = responses.first&.value

            case type
            when :star
              number = Integer(raw, 10, exception: false)
              number&.between?(1, 5) ? number : nil
            when :number
              Integer(raw, 10, exception: false)
            when :thumbs
              { "+1" => "up", "-1" => "down" }[raw]
            when :textarea
              raw.presence
            when :radio, :dropdown
              self.class.plain_text(responses.first&.survey_field_option&.html).presence
            when :checkbox
              responses.filter_map do |response|
                self.class.plain_text(response.survey_field_option&.html).presence
              end
            end
          end
        end
      end
    end
  end
end
