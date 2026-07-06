json.payload do
  json.array!(@documents) { |d| json.partial! 'custom/api/v1/models/captain/document', resource: d }
end
json.meta do
  json.total_count @documents.total_count
  json.page params[:page] || 1
end
