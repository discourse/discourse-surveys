# frozen_string_literal: true

RSpec.describe "Build survey" do
  # Fabricated users compose in Markdown, while a site defaults to the rich editor.
  fab!(:admin) { Fabricate(:admin, composition_mode: UserOption.composition_mode_types[:rich]) }
  fab!(:respondent) { Fabricate(:user, refresh_auto_groups: true) }

  let(:composer) { PageObjects::Components::Composer.new }
  let(:topic_page) { PageObjects::Pages::Topic.new }
  let(:builder) { PageObjects::Components::SurveyBuilder.new }
  let(:survey) { PageObjects::Components::Survey.new }
  let(:dialog) { PageObjects::Components::Dialog.new }

  before { enable_current_plugin }

  it "lets an author build a survey with a follow-up, then reword it without losing answers" do
    sign_in(admin)
    visit("/new-topic")
    expect(composer).to have_rich_editor
    composer.fill_title("How was your setup experience?")

    builder.open_from_composer
    expect(builder).to be_inline
    expect(builder).to be_posting_blocked

    builder.add_question("star").fill_question("questions.0", "How easy was setup?")
    builder.add_follow_up("questions.0")
    builder.fill_question("questions.0.followUps.0.question", "What got in the way?")
    builder
      .add_question("radio")
      .fill_question("questions.1", "Which device do you use?")
      .fill_choices("questions.1", "Desktop", "Phone")
      .save

    expect(builder).to be_closed
    expect(composer).to have_rich_editor_active
    expect(builder).to have_block_question("What got in the way?")

    composer.create

    expect(survey).to have_question("Which device do you use?")
    expect(survey).to have_no_question("What got in the way?")

    sign_in(respondent)
    visit(Topic.last.url)
    survey.field("How easy was setup?").select_star_rating(2)
    survey.field("What got in the way?").fill_textarea("The docs")
    survey.field("Which device do you use?").select_radio_option("Phone")
    survey.submit

    expect(survey).to have_submitted_message

    answered = SurveyField.find_by(question: "How easy was setup?")

    sign_in(admin)
    visit(Topic.last.url)
    topic_page.click_post_action_button(Topic.last.first_post, :edit)
    builder.open_from_block
    expect(builder).to be_inline
    expect(builder).to have_no_edit_toolbar
    expect(builder).to have_locked_question("questions.0")
    expect(builder).to have_locked_question("questions.0.followUps.0.question")
    expect(builder).to have_locked_question("questions.1")
    builder.delete_survey
    expect(dialog).to have_content(I18n.t("js.discourse_surveys.builder.confirm_delete_answered"))
    dialog.click_no
    builder.fill_question("questions.0", "How easy was the setup?").save

    expect(builder).to have_block_question("How easy was the setup?")

    composer.create

    expect(survey).to have_question("How easy was the setup?")
    expect(answered.reload).to have_attributes(
      question: "How easy was the setup?",
      survey_responses: [have_attributes(value: "2", user_id: respondent.id)],
    )
  end

  it "cancels, undoes, reopens, and confirms removal in the rich editor" do
    sign_in(admin)
    visit("/new-topic")
    expect(composer).to have_rich_editor
    introduction = "Tell us about your experience with the new setup."
    composer.rich_editor.send_keys(introduction)

    builder.open_from_composer
    builder.add_question("star").fill_question("questions.0", "How was setup?").cancel
    expect(builder).to be_closed
    expect(builder).to have_no_block
    expect(composer.rich_editor).to have_text(introduction, exact: true)

    builder.open_from_composer
    builder.add_question("thumbs").fill_question("questions.0", "Was this useful?").save
    expect(builder).to have_block_question("Was this useful?")
    composer.send_keys([SystemHelpers::PLATFORM_KEY_MODIFIER, "z"])
    expect(builder).to have_no_block
    expect(composer.rich_editor).to have_text(introduction, exact: true)

    builder.open_from_composer
    builder.add_question("thumbs").fill_question("questions.0", "Was this useful?").save
    builder.open_from_composer
    expect(builder).to be_inline
    builder.fill_question("questions.0", "Discard this change").cancel
    expect(builder).to be_closed
    expect(builder).to have_block_question("Was this useful?")

    builder.open_from_composer
    builder.fill_question("questions.0", "Was this page useful?").save
    expect(builder).to have_block_question("Was this page useful?")
    expect(builder).to have_single_block

    builder.open_from_block.delete_survey
    dialog.click_no
    expect(builder).to be_inline
    builder.delete_survey
    dialog.click_danger
    expect(builder).to be_closed
    expect(builder).to have_no_block
    expect(composer.rich_editor).to have_text(introduction, exact: true)

    composer.send_keys([SystemHelpers::PLATFORM_KEY_MODIFIER, "z"])
    expect(builder).to have_block_question("Was this page useful?")
  end

  context "with the Markdown editor" do
    before do
      admin.user_option.update!(composition_mode: UserOption.composition_mode_types[:markdown])
      sign_in(admin)
      visit("/new-topic")
    end

    it "inserts, reopens, removes, and rejects unsupported survey markup" do
      builder.open_from_composer
      expect(builder).to be_modal
      builder.add_question("thumbs").fill_question("questions.0", "Was this useful?").save

      expect(composer).to have_value(<<~MARKUP)
        [survey]
        [thumbs question="Was this useful?" key=was_this_useful]
        [/thumbs]
        [/survey]
      MARKUP

      builder.open_from_composer
      builder.fill_question("questions.0", "Was this page useful?").save

      expect(composer).to have_value(<<~MARKUP)
        [survey]
        [thumbs question="Was this page useful?" key=was_this_useful]
        [/thumbs]
        [/survey]
      MARKUP

      composer.fill_content(<<~MARKUP)
        Before the survey

        [survey]
        [star question="How easy was setup?"]
        [/star]
        [/survey]

        After the survey
      MARKUP
      builder.open_from_composer.delete_survey
      dialog.click_danger

      expect(builder).to be_closed
      expect(composer).to have_value(/Before the survey\s+After the survey/)

      composer.fill_content(<<~MARKUP)
        [survey]
        Tell us about setup.
        [star question="How easy was setup?"]
        [/star]
        [/survey]
      MARKUP

      builder.open_from_composer

      expect(dialog).to have_content(I18n.t("js.discourse_surveys.builder.unsupported"))
      expect(builder).to be_closed
    end
  end
end
