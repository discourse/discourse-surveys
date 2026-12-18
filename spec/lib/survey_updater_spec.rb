# frozen_string_literal: true

describe DiscourseSurveys::SurveyUpdater do
  fab!(:admin)
  fab!(:user)

  before { SiteSetting.surveys_enabled = true }

  def answered_post(key: nil)
    attribute = key ? %( key="#{key}") : ""
    post = Fabricate(:post, user: admin, raw: <<~MD)
      [survey]
      [number#{attribute} question="Seats"]
      [/number]
      [/survey]
    MD
    field = post.surveys.first.survey_fields.first
    DiscourseSurveys::Helper.submit_response(post.id, "survey", { field.digest => "5" }, user)
    post
  end

  it "keeps the original response when a keyed question is reworded" do
    post = answered_post(key: "seats")
    response = SurveyResponse.find_by!(user_id: user.id)
    digest = response.survey_field.digest

    post.update!(raw: post.raw.sub("Seats", "Number of seats"))

    expect(response.reload.survey_field).to have_attributes(
      question: "Number of seats",
      digest: digest,
      question_key: "seats",
    )
    expect(response.value).to eq("5")
  end

  it "allows a wording correction on an existing unkeyed question" do
    post = answered_post
    response = SurveyResponse.find_by!(user_id: user.id)

    post.update!(raw: post.raw.sub("Seats", "Number of seats"))

    expect(response.reload.survey_field.question).to eq("Number of seats")
  end

  it "keeps every answer when all the unkeyed questions get a key in one edit" do
    post = Fabricate(:post, user: admin, raw: <<~MD)
      [survey]
      [number question="Seats"]
      [/number]
      [star question="Setup"]
      [/star]
      [/survey]
    MD
    seats, setup = post.surveys.first.survey_fields.order(:position)
    DiscourseSurveys::Helper.submit_response(
      post.id,
      "survey",
      { seats.digest => "5", setup.digest => "2" },
      user,
    )

    post.update!(raw: <<~MD)
      [survey]
      [number question="Seats" key=seats]
      [/number]
      [star question="Setup" key=setup]
      [/star]
      [/survey]
    MD

    expect(
      SurveyResponse.where(user_id: user.id).pluck(:survey_field_id, :value),
    ).to contain_exactly([seats.id, "5"], [setup.id, "2"])
    expect([seats.reload.question_key, setup.reload.question_key]).to eq(%w[seats setup])
  end

  it "adds a follow-up to an answered survey without inventing a past response" do
    post = answered_post
    field = SurveyResponse.find_by!(user_id: user.id).survey_field

    post.update!(raw: <<~MD)
      [survey]
      [number key="seats" question="Seats"]
      [/number]
      [textarea question="What limits your team?" show-if="seats:lte:5"]
      [/textarea]
      [/survey]
    MD

    expect(field.reload.question_key).to eq("seats")
    expect(field.survey.survey_fields.last.show_if).to eq("seats:lte:5")
    expect(field.survey.survey_responses.pluck(:survey_field_id, :value)).to eq([[field.id, "5"]])
  end

  it "rejects replacing an answered unkeyed question with a new keyed question in the same position" do
    post = answered_post
    replacement = post.raw.sub('question="Seats"', 'key="age" question="Age"')

    expect(post.update(raw: replacement)).to eq(false)
    expect(post.errors[:base]).to include(I18n.t("survey.cannot_edit"))
    expect(SurveyResponse.find_by!(user_id: user.id).survey_field.question).to eq("Seats")
  end

  it "applies choice order edits until the survey has answers" do
    post = Fabricate(:post, user: admin, raw: <<~MD)
      [survey]
      [radio question="Device" key=device]
      - Desktop
      - Phone
      [/radio]
      [/survey]
    MD
    original = post.raw
    post.update!(raw: original.sub("- Desktop\n- Phone", "- Phone\n- Desktop"))

    field = post.surveys.reload.first.survey_fields.first
    phone, desktop = field.survey_field_options
    expect([phone.html, desktop.html]).to eq(%w[Phone Desktop])

    DiscourseSurveys::Helper.submit_response(
      post.id,
      "survey",
      { field.digest => [phone.digest] },
      user,
    )

    expect(post.update(raw: original)).to eq(false)
    expect(post.errors[:base]).to include(I18n.t("survey.cannot_edit"))
    expect(SurveyResponse.find_by!(user_id: user.id).survey_field_option_id).to eq(phone.id)
  end

  it "rejects a type change without losing answers" do
    post = answered_post(key: "seats")

    expect(post.update(raw: post.raw.gsub("number", "textarea"))).to eq(false)
    expect(post.errors[:base]).to include(I18n.t("survey.cannot_edit"))
    expect(SurveyResponse.find_by!(user_id: user.id).value).to eq("5")
  end
end
