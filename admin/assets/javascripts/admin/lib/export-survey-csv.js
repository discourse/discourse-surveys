import getURL from "discourse/lib/get-url";

export default function exportSurveyCsv(surveyId, filterParams = {}) {
  const query = new URLSearchParams(filterParams).toString();
  const path = `/admin/plugins/discourse-surveys/surveys/${surveyId}/export-csv`;
  window.open(getURL(query ? `${path}?${query}` : path), "_blank");
}
