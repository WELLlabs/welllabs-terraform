// CloudFront Function (cloudfront-js-2.0), viewer-request, default behavior only.
// Real files (anything whose last path segment has an extension, e.g.
// /static/js/main.abc123.js, /manifest.json) are served from S3 as-is.
// Every other path is a React Router route (/datasets, /dataset-info, /api
// docs page, ...) and is served index.html so the SPA can render it.
function handler(event) {
  var request = event.request;
  var lastSegment = request.uri.split('/').pop();

  if (lastSegment.indexOf('.') === -1) {
    request.uri = '/index.html';
  }

  return request;
}
