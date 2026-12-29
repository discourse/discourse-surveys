# frozen_string_literal: true

RSpec.describe "Admin new survey button" do
  fab!(:admin) { Fabricate(:admin, composition_mode: UserOption.composition_mode_types[:rich]) }

  let(:composer) { PageObjects::Components::Composer.new }
  let(:builder) { PageObjects::Components::SurveyBuilder.new }
  let(:survey) { PageObjects::Components::Survey.new }

  before { enable_current_plugin }

  it "opens the composer with the inline survey builder in rich editor mode" do
    sign_in(admin)
    visit("/admin/plugins/discourse-surveys")

    find(".discourse-surveys-admin__new-survey").click

    expect(composer).to be_opened
    expect(composer).to have_rich_editor
    expect(builder).to be_inline

    composer.fill_title("Quick setup check")
    builder.add_question("star").fill_question("questions.0", "How easy was setup?").save
    expect(builder).to be_closed

    composer.create

    expect(survey).to have_question("How easy was setup?")
  end

  it "opens the composer with the survey builder modal in Markdown editor mode" do
    admin.user_option.update!(composition_mode: UserOption.composition_mode_types[:markdown])
    sign_in(admin)
    visit("/admin/plugins/discourse-surveys")

    find(".discourse-surveys-admin__new-survey").click

    expect(composer).to be_opened
    expect(builder).to be_modal

    builder.add_question("thumbs").fill_question("questions.0", "Was this useful?").save
    expect(builder).to be_closed
    expect(composer).to have_value(/\[survey\].*\[thumbs/m)
  end

  it "hides the button when surveys are disabled" do
    SiteSetting.surveys_enabled = false
    sign_in(admin)
    visit("/admin/plugins/discourse-surveys")

    expect(page).to have_no_css(".discourse-surveys-admin__new-survey")
  end
end
