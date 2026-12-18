# frozen_string_literal: true

if defined?(DiscourseWorkflows)
  RSpec.describe DiscourseWorkflows::Nodes::SurveySubmitted::V1, discourse_workflows: true do
    fab!(:user)
    fab!(:post)
    fab!(:survey) { Survey.create!(post: post, visibility: Survey.visibility[:everyone]) }

    before { SiteSetting.surveys_enabled = true }

    describe "#valid?" do
      it "skips secret surveys and events without a respondent" do
        expect(described_class.new(survey)).not_to be_valid
        survey.visibility = Survey.visibility[:secret]
        expect(described_class.new(survey, acting_user: user)).not_to be_valid
      end
    end

    describe "#matches?" do
      it "scopes the trigger to the selected topic" do
        trigger = described_class.new(survey, acting_user: user)
        expect(trigger.matches?(trigger_context(topic_ids: [post.topic_id]))).to eq(true)
        expect(trigger.matches?(trigger_context(topic_ids: [post.topic_id + 1]))).to eq(false)
      end
    end

    describe "#output" do
      it "omits out-of-range star ratings but keeps zero for number questions" do
        [
          ["low", :star, "0"],
          ["high", :star, "6"],
          ["count", :number, "0"],
        ].each do |key, type, value|
          field =
            survey.survey_fields.create!(
              question: key,
              digest: key,
              question_key: key,
              response_type: SurveyField.response_type[type],
              min: type == :number ? 0 : nil,
            )
          field.survey_responses.create!(user_id: user.id, value: value)
        end

        output = described_class.new(survey, acting_user: user).output

        expect(output).to match_node_output_schema(described_class)
        expect(output[:answers]).to eq([{ key: "count", value: 0 }])
      end
    end

    describe "event dispatch" do
      it "sends only the respondent's keyed numeric answers" do
        graph = build_workflow_graph { |builder| builder.node "survey", described_class.identifier }
        Fabricate(
          :discourse_workflows_workflow,
          created_by: Fabricate(:admin),
          published: true,
          **graph,
        )

        rating =
          survey.survey_fields.create!(
            question: "Rate setup",
            digest: "rating",
            question_key: "setup",
            response_type: SurveyField.response_type[:star],
          )
        comment =
          survey.survey_fields.create!(
            question: "Why?",
            digest: "reason",
            question_key: "reason",
            response_type: SurveyField.response_type[:textarea],
          )
        rating.survey_responses.create!(user_id: post.user_id, value: "3")
        DiscourseSurveys::Helper.submit_response(
          post.id,
          survey.name,
          { rating.digest => "2", comment.digest => "123" },
          user,
        )

        data = Jobs::DiscourseWorkflows::ExecuteWorkflow.jobs.sole["args"].first["trigger_data"]
        expect(data).to match_node_output_schema(described_class)
        expect(data["answers"]).to eq([{ "key" => "setup", "value" => 2 }])
        expect(data.dig("user", "id")).to eq(user.id)
        expect(data.dig("actor", "id")).to eq(user.id)
      end
    end
  end
end
