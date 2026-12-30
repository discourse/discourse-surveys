# frozen_string_literal: true

if defined?(DiscourseWorkflows)
  RSpec.describe DiscourseWorkflows::Nodes::SurveySubmitted::V1, discourse_workflows: true do
    fab!(:user) { Fabricate(:user, refresh_auto_groups: true) }
    fab!(:post)
    fab!(:survey) { Survey.create!(post: post, name: "feedback", title: "What&#39;s working?") }

    before { SiteSetting.surveys_enabled = true }

    def create_field(key:, type:, options: [], min: nil)
      field =
        survey.survey_fields.create!(
          question: key,
          digest: key,
          question_key: key,
          response_type: SurveyField.response_type[type],
          min: min,
        )
      options.each do |html|
        field.survey_field_options.create!(html: html, digest: Digest::MD5.hexdigest(html))
      end
      field
    end

    describe "#valid?" do
      it "accepts secret and public surveys and rejects missing respondents or unreadable posts" do
        expect(described_class.new(survey, acting_user: user)).to be_valid
        expect(described_class.new(survey)).not_to be_valid

        survey.update!(visibility: Survey.visibility[:everyone])
        expect(described_class.new(survey, acting_user: user)).to be_valid

        private_category = Fabricate(:private_category, group: Fabricate(:group))
        private_topic = Fabricate(:topic, category: private_category)
        private_post = Fabricate(:post, topic: private_topic)
        private_survey = Survey.create!(post: private_post)
        expect(described_class.new(private_survey, acting_user: user)).not_to be_valid
      end
    end

    describe "#matches?" do
      it "scopes the trigger by survey_id and topic filters" do
        trigger = described_class.new(survey, acting_user: user)
        expect(trigger.matches?(trigger_context(survey_id: survey.id))).to eq(true)
        expect(trigger.matches?(trigger_context(survey_id: survey.id + 1))).to eq(false)
        expect(trigger.matches?(trigger_context(topic_ids: [post.topic_id]))).to eq(true)
        expect(trigger.matches?(trigger_context(topic_ids: [post.topic_id + 1]))).to eq(false)
      end
    end

    describe ".load_options_context" do
      it "lists active surveys matching the filter and omits deleted posts" do
        deleted_post = Fabricate(:post)
        deleted_survey = Survey.create!(post: deleted_post, name: "deleted-survey")
        deleted_post.trash!

        context =
          Struct
            .new(:method_name, :filter) do
              def matches_filter?(label)
                filter.blank? || label.downcase.include?(filter.downcase)
              end
            end
            .new("surveys", "working")

        options = described_class.load_options_context(context)
        expect(options).to eq([{ id: survey.id, name: "What's working? (#{post.topic.title})" }])
        expect(options.map { |o| o[:id] }).not_to include(deleted_survey.id)
      end
    end

    describe ".output_schemas" do
      it "derives typed answer properties when survey_id is configured" do
        create_field(key: "satisfaction", type: :radio, options: %w[Good Bad])
        create_field(key: "channels", type: :checkbox, options: %w[Email Chat])
        create_field(key: "overall", type: :star)
        create_field(key: "score", type: :number)
        create_field(key: "recommend", type: :thumbs)
        create_field(key: "improve", type: :textarea)

        generic = described_class.output_schemas({})
        expect(generic.first.dig("properties", "answers", "properties")).to be_nil

        typed = described_class.output_schemas({ "survey_id" => survey.id })
        properties = typed.first.dig("properties", "answers", "properties")
        expect(properties).to eq(
          "satisfaction" => {
            "type" => %w[string null],
          },
          "channels" => {
            "type" => "array",
            "items" => {
              "type" => "string",
            },
          },
          "overall" => {
            "type" => %w[integer null],
          },
          "score" => {
            "type" => %w[integer null],
          },
          "recommend" => {
            "type" => %w[string null],
          },
          "improve" => {
            "type" => %w[string null],
          },
        )
      end
    end

    describe "#output" do
      it "serializes all seven question types, keeps zero, and omits out-of-range star ratings" do
        radio = create_field(key: "satisfaction", type: :radio, options: ["Very <b>happy</b>"])
        dropdown = create_field(key: "visit_reason", type: :dropdown, options: %w[Help])
        checkbox = create_field(key: "topics", type: :checkbox, options: %w[Alpha Beta])
        textarea = create_field(key: "improve", type: :textarea)
        star_ok = create_field(key: "overall", type: :star)
        star_bad = create_field(key: "bad_star", type: :star)
        number = create_field(key: "count", type: :number, min: 0)
        thumbs_up = create_field(key: "recommend", type: :thumbs)
        thumbs_down = create_field(key: "followup", type: :thumbs)
        unanswered = create_field(key: "optional_note", type: :textarea)

        radio.survey_responses.create!(
          user_id: user.id,
          survey_field_option: radio.survey_field_options.first,
        )
        dropdown.survey_responses.create!(
          user_id: user.id,
          survey_field_option: dropdown.survey_field_options.first,
        )
        checkbox.survey_field_options.each do |option|
          checkbox.survey_responses.create!(user_id: user.id, survey_field_option: option)
        end
        textarea.survey_responses.create!(user_id: user.id, value: "Keep it simple")
        star_ok.survey_responses.create!(user_id: user.id, value: "4")
        star_bad.survey_responses.create!(user_id: user.id, value: "6")
        number.survey_responses.create!(user_id: user.id, value: "0")
        thumbs_up.survey_responses.create!(user_id: user.id, value: "+1")
        thumbs_down.survey_responses.create!(user_id: user.id, value: "-1")

        output = described_class.new(survey, acting_user: user).output

        expect(output).to match_node_output_schema(described_class)
        expect(output).to match_node_output_schema(
          described_class,
          configuration: {
            "survey_id" => survey.id,
          },
        )
        expect(output[:survey_title]).to eq("What's working?")
        expect(output[:topic][:id]).to eq(post.topic_id)
        expect(output[:answers]).to eq(
          "satisfaction" => "Very happy",
          "visit_reason" => "Help",
          "topics" => %w[Alpha Beta],
          "improve" => "Keep it simple",
          "overall" => 4,
          "bad_star" => nil,
          "count" => 0,
          "recommend" => "up",
          "followup" => "down",
          "optional_note" => nil,
        )
        expect(unanswered.question_key).to eq("optional_note")
      end
    end

    describe "event dispatch and built-in If routing" do
      it "fires on default secret surveys and exposes answers to condition:if" do
        graph = build_workflow_graph { |builder| builder.node "survey", described_class.identifier }
        Fabricate(
          :discourse_workflows_workflow,
          created_by: Fabricate(:admin),
          published: true,
          **graph,
        )

        satisfaction =
          create_field(key: "satisfaction", type: :radio, options: %w[Satisfied Dissatisfied])
        overall = create_field(key: "overall", type: :star)
        improve = create_field(key: "improve", type: :textarea)
        satisfaction.survey_responses.create!(
          user_id: post.user_id,
          survey_field_option: satisfaction.survey_field_options.first,
        )

        DiscourseSurveys::Helper.submit_response(
          post.id,
          survey.name,
          {
            satisfaction.digest => satisfaction.survey_field_options.last.digest,
            overall.digest => "2",
            improve.digest => "Docs need examples",
          },
          user,
        )

        data = Jobs::DiscourseWorkflows::ExecuteWorkflow.jobs.sole["args"].first["trigger_data"]
        expect(data).to match_node_output_schema(
          described_class,
          configuration: {
            "survey_id" => survey.id,
          },
        )
        expect(data["answers"]).to eq(
          "satisfaction" => "Dissatisfied",
          "overall" => 2,
          "improve" => "Docs need examples",
        )
        expect(data.dig("user", "id")).to eq(user.id)
        expect(data.dig("actor", "id")).to eq(user.id)

        if_config = {
          "combinator" => "and",
          "conditions" => [
            {
              "id" => "1",
              "leftValue" => "={{ $json.answers.satisfaction }}",
              "rightValue" => "Dissatisfied",
              "operator" => {
                "type" => "string",
                "operation" => "equals",
              },
            },
            {
              "id" => "2",
              "leftValue" => "={{ $json.answers.overall }}",
              "rightValue" => 2,
              "operator" => {
                "type" => "number",
                "operation" => "lte",
              },
            },
          ],
          "options" => {
          },
        }

        if_node = DiscourseWorkflows::Nodes::If::V1.new(parameters: if_config)
        items = [{ "json" => data }]
        resolver_context = { "$json" => data }
        sandbox = DiscourseWorkflows::JsSandbox.new(resolver_context)
        resolver = DiscourseWorkflows::ExpressionResolver.new(resolver_context, sandbox: sandbox)
        begin
          ctx =
            DiscourseWorkflows::Executor::NodeExecutionContext.new(
              input_items: items,
              resolver: resolver,
              parameters: if_config,
              property_schema: DiscourseWorkflows::Nodes::If::V1.property_schema,
              node_identifier: DiscourseWorkflows::Nodes::If::V1.identifier,
              resolver_context: resolver_context,
            )
          expect(if_node.execute(ctx)).to eq([items, []])
        ensure
          resolver.dispose
          sandbox.dispose
        end
      end
    end
  end
end
