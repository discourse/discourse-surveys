import { fn, hash } from "@ember/helper";
import { trustHTML } from "@ember/template";
import BackButton from "discourse/components/back-button";
import DMenu from "discourse/float-kit/components/d-menu";
import getURL from "discourse/lib/get-url";
import DButton from "discourse/ui-kit/d-button";
import DConditionalLoadingSpinner from "discourse/ui-kit/d-conditional-loading-spinner";
import DDropdownMenu from "discourse/ui-kit/d-dropdown-menu";
import DFilterInput from "discourse/ui-kit/d-filter-input";
import DPageSubheader from "discourse/ui-kit/d-page-subheader";
import { i18n } from "discourse-i18n";
import AdminSurveyFilters from "discourse/plugins/discourse-surveys/admin/components/admin-survey-filters";
import AdminSurveyResponsesTable from "discourse/plugins/discourse-surveys/admin/components/admin-survey-responses-table";

<template>
  <div class="discourse-surveys-admin admin-detail">
    <BackButton
      @label="discourse_surveys.admin.back_to_surveys"
      @route="adminPlugins.show.discourse-surveys-export.index"
    />

    {{#let @controller.model.survey as |survey|}}
      <div class="survey-responses-header">
        <DPageSubheader
          @titleLabel={{trustHTML (if survey.title survey.title survey.name)}}
        />
        <DMenu
          @icon="ellipsis-vertical"
          @identifier="survey-responses-menu"
          @placement="bottom-end"
          @title={{i18n "more_options"}}
          @triggerClass="btn-default"
        >
          <:content as |menu|>
            <DDropdownMenu as |dropdown|>
              {{#if @controller.isFiltered}}
                {{#if @controller.model.matching_count}}
                  <dropdown.item>
                    <DButton
                      class="btn-transparent surveys-admin-export-matching"
                      @action={{fn @controller.exportMatching menu.close}}
                      @icon="download"
                      @translatedLabel={{i18n
                        "discourse_surveys.admin.export_matching"
                        count=@controller.model.matching_count
                      }}
                    />
                  </dropdown.item>
                {{/if}}
                <dropdown.item>
                  <DButton
                    class="btn-transparent surveys-admin-export-csv"
                    @action={{fn @controller.exportAll menu.close}}
                    @icon="download"
                    @translatedLabel={{i18n
                      "discourse_surveys.admin.export_all"
                      count=survey.response_count
                    }}
                  />
                </dropdown.item>
              {{else if survey.response_count}}
                <dropdown.item>
                  <DButton
                    class="btn-transparent surveys-admin-export-csv"
                    @action={{fn @controller.exportAll menu.close}}
                    @icon="download"
                    @label="discourse_surveys.admin.export_csv"
                  />
                </dropdown.item>
              {{/if}}
              {{#if survey.post_url}}
                <dropdown.item>
                  <DButton
                    class="btn-transparent"
                    @href={{getURL survey.post_url}}
                    @icon="link"
                    @label="discourse_surveys.admin.view_post"
                  />
                </dropdown.item>
              {{/if}}
            </DDropdownMenu>
          </:content>
        </DMenu>
      </div>

      {{#if survey.response_count}}
        <div class="survey-responses-filters">
          <DFilterInput
            class="no-blur"
            placeholder={{i18n "discourse_surveys.admin.search_respondents"}}
            @containerClass="survey-responses-filters__search"
            @filterAction={{@controller.searchRespondents}}
            @icons={{hash left="magnifying-glass"}}
            @onClearInput={{@controller.clearRespondent}}
            @value={{@controller.respondent}}
          />
          <AdminSurveyFilters
            @fields={{@controller.model.fields}}
            @filters={{@controller.answerFilters}}
            @onChange={{@controller.setFilters}}
            @onClear={{@controller.clearFilters}}
          />
        </div>

        <p class="survey-responses-count" role="status">
          {{#if @controller.isFiltered}}
            {{i18n
              "discourse_surveys.admin.matching_count"
              matching=@controller.model.matching_count
              count=survey.response_count
            }}
          {{else}}
            {{i18n
              "discourse_surveys.admin.response_count"
              count=survey.response_count
            }}
          {{/if}}
        </p>
      {{/if}}

      {{#if @controller.model.responses.length}}
        <AdminSurveyResponsesTable
          @canLoadMore={{@controller.canLoadMore}}
          @fields={{@controller.model.fields}}
          @loadMore={{@controller.loadMore}}
          @loading={{@controller.loading}}
          @openResponse={{@controller.openResponse}}
          @responses={{@controller.model.responses}}
        />
      {{else}}
        <div class="admin-plugin-config-area__empty-list">
          {{#if @controller.isFiltered}}
            {{i18n "discourse_surveys.admin.no_matches"}}
            <DButton
              class="btn-default btn-small"
              @action={{@controller.clearFilters}}
              @label="discourse_surveys.admin.filters.clear"
            />
          {{else}}
            {{i18n "discourse_surveys.admin.no_responses"}}
          {{/if}}
        </div>
      {{/if}}
    {{/let}}
    <DConditionalLoadingSpinner @condition={{@controller.loading}} />
  </div>
</template>
