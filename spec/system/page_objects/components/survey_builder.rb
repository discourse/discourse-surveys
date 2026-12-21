# frozen_string_literal: true

module PageObjects
  module Components
    class SurveyBuilder < PageObjects::Components::Base
      BUILDER_SELECTOR = ".survey-builder"
      BLOCK_SELECTOR = ".composer-survey-node"

      def open_from_composer
        find(".toolbar-menu__options-trigger").click
        find("button[data-name='survey-builder']").click
        self
      end

      def open_from_block
        find(BLOCK_SELECTOR).click
        PageObjects::Components::ComposerPreviewToolbar.new.click_control(
          "composer-preview-toolbar__survey-edit",
        )
        self
      end

      def inline?
        has_css?(".ProseMirror #{BUILDER_SELECTOR}.--inline") && has_no_css?(".d-modal")
      end

      def modal?
        has_css?(".d-modal#{BUILDER_SELECTOR}")
      end

      def posting_blocked?
        has_css?("#reply-control .save-or-cancel .create.disabled")
      end

      def has_no_block?
        has_no_css?(BLOCK_SELECTOR)
      end

      def has_single_block?
        has_css?(BLOCK_SELECTOR, count: 1)
      end

      def has_block_question?(text)
        has_css?("#{BLOCK_SELECTOR} .survey-composer-preview__question", text: text)
      end

      def add_question(type)
        picker.click if find(BUILDER_SELECTOR)[:class].split.include?("--inline")
        find("#{BUILDER_SELECTOR} .survey-builder__add-type[data-question-type='#{type}']").click
        self
      end

      def add_with_command(command)
        picker.send_keys(command, :enter)
        self
      end

      def has_focused_question?(path)
        has_css?("#{BUILDER_SELECTOR} [data-name='#{path}.text'] input:focus")
      end

      def has_empty_picker?
        picker.value.empty?
      end

      def move_question_up(index)
        all(".survey-builder__questions .d-reorderable-list__handle", minimum: index + 1)[
          index
        ].click
        find(".d-reorderable-list__move-item.--up").click
        self
      end

      def has_question_text?(path, text)
        form.field("#{path}.text").has_value?(text)
      end

      def toggle_preview
        find("#{BUILDER_SELECTOR} .survey-builder__toggle-preview").click
        self
      end

      def add_follow_up(path)
        question(path).find(":scope > .survey-builder-question__add-follow-up").click
        self
      end

      def fill_question(path, text)
        form.field("#{path}.text").fill_in(text)
        self
      end

      def fill_choices(path, *choices)
        choices.each_with_index do |choice, index|
          form.field("#{path}.choices.#{index}").fill_in(choice)
        end
        self
      end

      def has_rule?(path, operator:, value:)
        rule = path.delete_suffix("question") + "when"

        form.field("#{rule}.op").has_value?(operator) &&
          form.field("#{rule}.value").has_value?(value.to_s)
      end

      def has_answer_type?(path, type)
        form.field("#{path}.type").has_value?(type)
      end

      def preview
        PageObjects::Components::Survey.new("#{BUILDER_SELECTOR} .survey-builder__preview .survey")
      end

      def save
        find("#{BUILDER_SELECTOR} .survey-builder__save").click
        self
      end

      def cancel
        find("#{BUILDER_SELECTOR} .survey-builder__cancel").click
        self
      end

      def closed?
        has_no_css?(BUILDER_SELECTOR)
      end

      private

      def picker
        find("#{BUILDER_SELECTOR} .survey-builder__picker-input")
      end

      def form
        PageObjects::Components::FormKit.new("#{BUILDER_SELECTOR} .form-kit")
      end

      def question(path)
        find("#{BUILDER_SELECTOR} .survey-builder-question[data-question-path='#{path}']")
      end
    end
  end
end
