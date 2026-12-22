import { trustHTML } from "@ember/template";
import BackButton from "discourse/components/back-button";
import getURL from "discourse/lib/get-url";
import DConditionalLoadingSpinner from "discourse/ui-kit/d-conditional-loading-spinner";
import DLoadMore from "discourse/ui-kit/d-load-more";
import DPageSubheader from "discourse/ui-kit/d-page-subheader";
import { i18n } from "discourse-i18n";
import AdminSurveyResponse from "discourse/plugins/discourse-surveys/admin/components/admin-survey-response";

<template>
  <div class="discourse-surveys-admin admin-detail">
    <BackButton
      @label="discourse_surveys.admin.back_to_surveys"
      @route="adminPlugins.show.discourse-surveys-export.index"
    />

    {{#let @controller.model.survey as |survey|}}
      <DPageSubheader
        @titleLabel={{trustHTML (if survey.title survey.title survey.name)}}
      >
        <:actions as |actions|>
          {{#if survey.response_count}}
            <actions.Default
              class="surveys-admin-export-csv"
              @action={{@controller.exportCsv}}
              @icon="download"
              @label="discourse_surveys.admin.export_csv"
            />
          {{/if}}
        </:actions>
      </DPageSubheader>

      <p class="surveys-admin-responses-summary">
        <span>{{i18n
            "discourse_surveys.admin.response_count"
            count=survey.response_count
          }}</span>
        {{#if survey.topic_id}}
          <a href={{getURL survey.post_url}}>{{survey.topic_title}}</a>
        {{/if}}
      </p>
    {{/let}}

    <DLoadMore
      @action={{@controller.loadMore}}
      @enabled={{@controller.canLoadMore}}
      @isLoading={{@controller.loading}}
    >
      {{#each @controller.model.responses as |response|}}
        <AdminSurveyResponse @response={{response}} />
      {{else}}
        <div class="admin-plugin-config-area__empty-list">
          {{i18n "discourse_surveys.admin.no_responses"}}
        </div>
      {{/each}}
    </DLoadMore>
    <DConditionalLoadingSpinner @condition={{@controller.loading}} />
  </div>
</template>
