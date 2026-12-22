# frozen_string_literal: true

module PageObjects
  module Components
    class Survey < PageObjects::Components::Base
      def initialize(selector = ".survey", parent = nil)
        @selector = selector
        @parent = parent || page
      end

      def component
        @parent.find(@selector, wait: 10)
      end

      def has_title?(title)
        component.has_css?(".survey-title", text: title)
      end

      def has_no_title?
        component.has_no_css?(".survey-title")
      end

      def has_submitted_message?
        component.has_css?(".survey-submitted")
      end

      def has_no_submitted_message?
        component.has_no_css?(".survey-submitted")
      end

      def submit_button
        component.find("button.submit-response")
      end

      def submit_button_disabled?
        component.has_css?("button.submit-response[disabled]")
      end

      def submit_button_enabled?
        component.has_css?("button.submit-response:not([disabled])")
      end

      def submit
        submit_button.click
        self
      end

      def field(question_text)
        SurveyField.new(question_text, component)
      end

      def has_no_field?(question_text)
        component.has_no_css?(".field-question", text: question_text)
      end

      def has_field?(question_text)
        component.has_css?(".field-question", text: question_text)
      end

      alias_method :has_question?, :has_field?
      alias_method :has_no_question?, :has_no_field?
    end

    class SurveyField < PageObjects::Components::Base
      def initialize(question_text, parent)
        @question_text = question_text
        @parent = parent
      end

      def component
        @parent.find(".field-question", text: @question_text).ancestor(".survey-field")
      end

      def select_radio_option(option_text)
        component.find(".field-radio .survey-field-option", text: option_text, match: :first).click
        self
      end

      def select_checkbox_option(option_text)
        component.find(
          ".field-checkbox .survey-field-option",
          text: option_text,
          match: :first,
        ).click
        self
      end

      def select_dropdown_option(option_text)
        component.find(".field-dropdown select").select(option_text)
        self
      end

      def select_number(value)
        component.find(".field-number li", text: value.to_s).click
        self
      end

      def enter_number(value)
        component.find(".field-number input[type=number]").fill_in(with: value.to_s)
        self
      end

      def fill_textarea(text)
        component.find(".field-textarea textarea").fill_in(with: text)
        self
      end

      def select_star_rating(rating)
        component.find(".field-star label[for$='-#{rating}']").click
        self
      end

      def select_thumbs_up
        component.find(".field-thumbs label.thumbs-up").click
        self
      end

      def select_thumbs_down
        component.find(".field-thumbs label.thumbs-down").click
        self
      end

      def has_selected_option?(option_text)
        component.has_css?(".d-icon-far-circle-check, .d-icon-far-square-check", visible: true)
      end

      def has_required_indicator?
        component.has_css?(".field-question__required", text: "*")
      end

      def has_no_required_indicator?
        component.has_no_css?(".field-question__required")
      end

      def has_error?
        @parent.has_css?(".survey-field.--invalid .field-question", text: @question_text) &&
          component.has_css?(".survey-field__error")
      end

      def has_no_error?
        @parent.has_no_css?(".survey-field.--invalid .field-question", text: @question_text) &&
          component.has_no_css?(".survey-field__error")
      end
    end
  end
end
