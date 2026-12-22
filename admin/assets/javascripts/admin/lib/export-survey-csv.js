import getURL from "discourse/lib/get-url";

export default function exportSurveyCsv(surveyId) {
  window.open(
    getURL(`/admin/plugins/discourse-surveys/surveys/${surveyId}/export-csv`),
    "_blank"
  );
}
