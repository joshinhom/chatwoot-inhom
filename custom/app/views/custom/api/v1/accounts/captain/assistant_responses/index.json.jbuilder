json.payload do
  json.array!(@responses) { |r| json.partial! 'custom/api/v1/models/captain/assistant_response', resource: r }
end
json.meta do
  json.total_count @responses.total_count
  json.page params[:page] || 1
end
