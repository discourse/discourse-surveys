import { trustHTML } from "@ember/template";
import BackButton from "discourse/components/back-button";
import DConditionalLoadingSpinner from "discourse/ui-kit/d-conditional-loading-spinner";
import DPageSubheader from "discourse/ui-kit/d-page-subheader";
import { i18n } from "discourse-i18n";
import AdminSurveyResponsesTable from "discourse/plugins/discourse-surveys/admin/components/admin-survey-responses-table";

<template>
  <div class="discourse-surveys-admin admin-detail">
    <BackButton
      @label="discourse_surveys.admin.back_to_surveys"
      @route="adminPlugins.show.discourse-surveys-export.index"
    />

    {{#let @controller.model.survey as |survey|}}
      <DPageSubheader
        @descriptionLabel={{i18n
          "discourse_surveys.admin.response_count"
          count=survey.response_count
        }}
        @titleLabel={{trustHTML (if survey.title survey.title survey.name)}}
      >
        <:actions as |actions|>
          {{#if survey.topic_id}}
            <actions.Default
              @action={{@controller.viewTopic}}
              @label="discourse_surveys.admin.view_topic"
            />
          {{/if}}
          {{#if survey.response_count}}
            <actions.Default
              @action={{@controller.exportCsv}}
              @label="discourse_surveys.admin.export_csv"
            />
          {{/if}}
        </:actions>
      </DPageSubheader>

      {{#if survey.response_count}}
        <AdminSurveyResponsesTable
          @canLoadMore={{@controller.canLoadMore}}
          @fields={{@controller.model.fields}}
          @loadMore={{@controller.loadMore}}
          @loading={{@controller.loading}}
          @responses={{@controller.model.responses}}
        />
      {{else}}
        <div class="admin-plugin-config-area__empty-list">
          {{i18n "discourse_surveys.admin.no_responses"}}
        </div>
      {{/if}}
    {{/let}}
    <DConditionalLoadingSpinner @condition={{@controller.loading}} />
  </div>
</template>
