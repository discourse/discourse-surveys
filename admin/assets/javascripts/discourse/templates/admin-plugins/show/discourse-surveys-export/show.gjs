import { concat } from "@ember/helper";
import { trustHTML } from "@ember/template";
import BackButton from "discourse/components/back-button";
import DMenu from "discourse/float-kit/components/d-menu";
import getURL from "discourse/lib/get-url";
import DButton from "discourse/ui-kit/d-button";
import DConditionalLoadingSpinner from "discourse/ui-kit/d-conditional-loading-spinner";
import DDropdownMenu from "discourse/ui-kit/d-dropdown-menu";
import DFilterControls from "discourse/ui-kit/d-filter-controls";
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
          <:content>
            <DDropdownMenu as |dropdown|>
              <dropdown.item>
                <DButton
                  class="btn-transparent"
                  data-auto-route="true"
                  @href={{getURL
                    (concat
                      "/admin/plugins/discourse-surveys/surveys/"
                      survey.id
                      "/export-csv"
                    )
                  }}
                  @icon="download"
                  @label="discourse_surveys.admin.export_all"
                />
              </dropdown.item>
              {{#if survey.topic_id}}
                <dropdown.item>
                  <DButton
                    class="btn-transparent"
                    @href={{getURL (concat "/t/" survey.topic_id)}}
                    @icon="link"
                    @label="discourse_surveys.admin.view_topic"
                  />
                </dropdown.item>
              {{/if}}
            </DDropdownMenu>
          </:content>
        </DMenu>
      </div>

      {{#if survey.response_count}}
        <DFilterControls
          @array={{@controller.model.responses}}
          @dropdownFilterQueryParams={{@controller.questionQueryParams}}
          @dropdownOptions={{@controller.questionDropdowns}}
          @dropdownValue={{@controller.filters}}
          @filterDropdownsExpanded={{@controller.isFiltered}}
          @initialTextFilter={{@controller.filters.username}}
          @inputPlaceholder={{i18n "discourse_surveys.admin.search_username"}}
          @loading={{@controller.loading}}
          @noResultsMessage={{i18n "search.no_results"}}
          @onDropdownFilterChange={{@controller.onQuestionChange}}
          @onResetFilters={{@controller.onResetFilters}}
          @onTextFilterChange={{@controller.onUsernameChange}}
          @textFilterQueryParam="username"
        >
          <:aboveContent>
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
          </:aboveContent>
          <:content as |responses|>
            <AdminSurveyResponsesTable
              @canLoadMore={{@controller.canLoadMore}}
              @fields={{@controller.model.fields}}
              @loadMore={{@controller.loadMore}}
              @loading={{@controller.loading}}
              @openResponse={{@controller.openResponse}}
              @responses={{responses}}
            />
          </:content>
        </DFilterControls>
      {{else}}
        <div class="admin-plugin-config-area__empty-list">
          {{i18n "discourse_surveys.admin.no_responses"}}
        </div>
      {{/if}}
    {{/let}}
    <DConditionalLoadingSpinner @condition={{@controller.loading}} />
  </div>
</template>
