# frozen_string_literal: true

module PageObjects
  module Modals
    class SurveyBuilder < PageObjects::Modals::Base
      MODAL_SELECTOR = ".survey-builder"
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

      def has_block_question?(text)
        has_css?("#{BLOCK_SELECTOR} .survey-composer-preview__question", text: text)
      end

      def add_question(type)
        find("#{MODAL_SELECTOR} .survey-builder__add-type[data-question-type='#{type}']").click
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
        PageObjects::Components::Survey.new("#{MODAL_SELECTOR} .survey-builder__preview .survey")
      end

      def save
        find("#{MODAL_SELECTOR} .survey-builder__save").click
        self
      end

      def closed?
        has_no_css?(MODAL_SELECTOR)
      end

      private

      def form
        PageObjects::Components::FormKit.new("#{MODAL_SELECTOR} .form-kit")
      end

      def question(path)
        find("#{MODAL_SELECTOR} .survey-builder-question[data-question-path='#{path}']")
      end
    end
  end
end
