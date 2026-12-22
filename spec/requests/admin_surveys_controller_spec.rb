# frozen_string_literal: true

RSpec.describe DiscourseSurveys::AdminSurveysController do
  fab!(:admin)
  fab!(:user)

  before { SiteSetting.surveys_enabled = true }

  let(:create_survey) do
    lambda do |post_record, raw|
      surveys = DiscourseSurveys::Helper.extract(raw, post_record.topic_id, post_record.user_id)
      surveys.each { |survey| DiscourseSurveys::Helper.create!(post_record.id, survey) }
      Survey.find_by(post_id: post_record.id)
    end
  end

  describe "#index" do
    context "when not logged in" do
      it "returns 404" do
        get "/admin/plugins/discourse-surveys/surveys.json"
        expect(response.status).to eq(404)
      end
    end

    context "when logged in as a regular user" do
      before { sign_in(user) }

      it "returns 404" do
        get "/admin/plugins/discourse-surveys/surveys.json"
        expect(response.status).to eq(404)
      end
    end

    context "when logged in as admin" do
      before { sign_in(admin) }

      it "returns an empty list when no surveys exist" do
        get "/admin/plugins/discourse-surveys/surveys.json"
        expect(response.status).to eq(200)
        expect(response.parsed_body["surveys"]).to eq([])
      end

      it "returns surveys with metadata" do
        post_record = Fabricate(:post, user: admin)
        survey = create_survey.call(post_record, <<~MD)
          [survey name="feedback"]
          [radio question="Rating:"]
          - Good
          - Bad
          [/radio]
          [/survey]
        MD

        get "/admin/plugins/discourse-surveys/surveys.json"
        expect(response.status).to eq(200)

        surveys = response.parsed_body["surveys"]
        expect(surveys.length).to eq(1)
        expect(surveys[0]["name"]).to eq("feedback")
        expect(surveys[0]["field_count"]).to eq(1)
        expect(surveys[0]["response_count"]).to eq(0)
        expect(surveys[0]["topic_id"]).to eq(post_record.topic_id)
      end

      it "returns correct response counts" do
        post_record = Fabricate(:post, user: admin)
        survey = create_survey.call(post_record, <<~MD)
          [survey name="test"]
          [radio question="Pick one:"]
          - Alpha
          - Beta
          [/radio]
          [/survey]
        MD

        field = survey.survey_fields.first
        option = field.survey_field_options.first
        DiscourseSurveys::Helper.submit_response(
          post_record.id,
          survey.name,
          { field.digest => option.digest },
          user,
        )

        get "/admin/plugins/discourse-surveys/surveys.json"
        expect(response.parsed_body["surveys"][0]["response_count"]).to eq(1)
      end

      it "paginates results and includes load_more_surveys URL" do
        (DiscourseSurveys::AdminSurveysController::PAGE_SIZE + 1).times do |i|
          post_record = Fabricate(:post, user: admin)

          create_survey.call(post_record, <<~MD)
            [survey name="s#{i}"]
            [radio question="Q:"]
            - A
            [/radio]
            [/survey]
          MD
        end

        get "/admin/plugins/discourse-surveys/surveys.json"
        body = response.parsed_body
        expect(body["surveys"].length).to eq(DiscourseSurveys::AdminSurveysController::PAGE_SIZE)
        expect(body["total_rows_surveys"]).to eq(
          DiscourseSurveys::AdminSurveysController::PAGE_SIZE + 1,
        )
        expect(body["load_more_surveys"]).to include("page=1")

        get "/admin/plugins/discourse-surveys/surveys.json?page=1"
        body = response.parsed_body
        expect(body["surveys"].length).to eq(1)
        expect(body["load_more_surveys"]).to be_nil
      end

      it "excludes surveys on deleted posts" do
        post_record = Fabricate(:post, user: admin)
        create_survey.call(post_record, <<~MD)
          [survey name="deleted"]
          [radio question="Q:"]
          - A
          [/radio]
          [/survey]
        MD

        post_record.trash!

        get "/admin/plugins/discourse-surveys/surveys.json"
        expect(response.parsed_body["surveys"]).to eq([])
      end
    end
  end

  describe "#responses" do
    fab!(:alice) { Fabricate(:user, username: "alice") }
    fab!(:bob) { Fabricate(:user, username: "bob") }

    let(:survey) { create_survey.call(Fabricate(:post, user: admin), <<~MD) }
        [survey name="full" title="Team survey"]
        [checkbox question="Favorite **colors**:"]
        - Red
        - Blue
        - Green
        [/checkbox]
        [thumbs question="Happy?"]
        [/thumbs]
        [textarea question="Comments:" required="false"]
        [/textarea]
        [/survey]
      MD
    let(:colors) { survey.survey_fields[0] }
    let(:happy) { survey.survey_fields[1] }
    let(:comments) { survey.survey_fields[2] }
    let(:red) { colors.survey_field_options[0].id }
    let(:blue) { colors.survey_field_options[1].id }
    let(:green) { colors.survey_field_options[2].id }

    before do
      freeze_time(2.days.ago) do
        # inserted out of order on purpose
        respond(alice, [green, red], "+1", "Great!")
      end
      respond(bob, [blue], "+1", "")
    end

    def respond(user, option_ids, thumb, comment)
      option_ids.each do |id|
        SurveyResponse.create!(user_id: user.id, survey_field: colors, survey_field_option_id: id)
      end
      SurveyResponse.create!(user_id: user.id, survey_field: happy, value: thumb)
      SurveyResponse.create!(user_id: user.id, survey_field: comments, value: comment)
    end

    def get_responses(params = {})
      get "/admin/plugins/discourse-surveys/surveys/#{survey.id}/responses.json", params: params
    end

    def usernames
      response.parsed_body["responses"].map { |r| r["username"] }
    end

    it "is not available to moderators" do
      sign_in(Fabricate(:moderator))
      get_responses
      expect(response.status).to eq(403)
    end

    context "when logged in as admin" do
      before { sign_in(admin) }

      it "returns 404 for an unknown survey" do
        get "/admin/plugins/discourse-surveys/surveys/-1/responses.json"
        expect(response.status).to eq(404)
      end

      it "lists respondents newest first, with answers in survey order and no emails" do
        get_responses

        expect(response.status).to eq(200)
        expect(usernames).to eq(%w[bob alice])
        expect(response.parsed_body["survey"]).to include("response_count" => 2)
        expect(response.parsed_body["fields"].first).to include(
          "type" => "checkbox",
          "question_text" => "Favorite colors:",
        )
        expect(response.parsed_body["responses"].last["answers"]).to eq(
          colors.id.to_s => [red, green],
          happy.id.to_s => "+1",
          comments.id.to_s => "Great!",
        )
        expect(response.body).not_to include(alice.email)
      end

      it "filters by username and by answers" do
        get_responses(username: "ALI")
        expect(usernames).to eq(%w[alice])
        expect(response.parsed_body["matching_count"]).to eq(1)
        expect(response.parsed_body["survey"]["response_count"]).to eq(2)

        get_responses("question_#{colors.id}" => red)
        expect(usernames).to eq(%w[alice])
        expect(response.parsed_body["responses"].first["answers"].size).to eq(3)

        get_responses("question_#{happy.id}" => "+1")
        expect(usernames).to eq(%w[bob alice])

        get_responses("question_#{colors.id}" => blue, "question_#{happy.id}" => "-1")
        expect(usernames).to eq([])
      end

      it "keeps the filters when loading more" do
        stub_const(DiscourseSurveys::AdminSurveysController, "PAGE_SIZE", 1) do
          respond(user, [red], "-1", "")
          get_responses("question_#{happy.id}" => "+1")
          expect(usernames).to eq(%w[bob])

          get response.parsed_body["load_more_responses"], as: :json
          expect(usernames).to eq(%w[alice])
          expect(response.parsed_body["load_more_responses"]).to be_nil
        end
      end
    end
  end

  describe "#export_csv" do
    context "when not logged in" do
      it "returns 404" do
        get "/admin/plugins/discourse-surveys/surveys/999/export-csv"
        expect(response.status).to eq(404)
      end
    end

    context "when logged in as admin" do
      before { sign_in(admin) }

      it "returns 404 for non-existent survey" do
        get "/admin/plugins/discourse-surveys/surveys/999/export-csv"
        expect(response.status).to eq(404)
      end

      it "exports CSV with no-responses message for a survey without responses" do
        post_record = Fabricate(:post, user: admin)
        survey = create_survey.call(post_record, <<~MD)
          [survey name="empty"]
          [radio question="Q:"]
          - A
          [/radio]
          [/survey]
        MD

        get "/admin/plugins/discourse-surveys/surveys/#{survey.id}/export-csv"
        expect(response.status).to eq(200)
        expect(response.headers["Content-Type"]).to include("text/csv")
        expect(response.headers["Content-Disposition"]).to include("attachment")

        csv = CSV.parse(response.body)
        expect(csv[0]).to eq([I18n.t("survey.csv.no_responses")])
      end

      it "exports CSV with user responses" do
        post_record = Fabricate(:post, user: admin)
        survey = create_survey.call(post_record, <<~MD)
          [survey name="full"]
          [radio question="Favorite color:"]
          - Red
          - Blue
          [/radio]
          [textarea question="Comments:"]
          [/textarea]
          [/survey]
        MD

        radio_field = survey.survey_fields.find { |f| f.question.include?("Favorite color") }
        text_field = survey.survey_fields.find { |f| f.question.include?("Comments") }
        red_option = radio_field.survey_field_options.find { |o| o.html.include?("Red") }

        DiscourseSurveys::Helper.submit_response(
          post_record.id,
          survey.name,
          { radio_field.digest => red_option.digest, text_field.digest => "Great survey!" },
          user,
        )

        get "/admin/plugins/discourse-surveys/surveys/#{survey.id}/export-csv"
        expect(response.status).to eq(200)

        csv = CSV.parse(response.body)
        expect(csv[0]).to include(I18n.t("survey.csv.username"), I18n.t("survey.csv.email"))
        expect(csv[1]).to include(user.username, user.email)
        expect(csv[1]).to include("Red")
        expect(csv[1]).to include("Great survey!")
      end
    end
  end
end
