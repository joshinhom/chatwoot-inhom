json.payload do
  json.array! @assistants do |assistant|
    json.partial! 'custom/api/v1/models/captain/assistant', resource: assistant
  end
end
json.meta do
  json.total_count @assistants.total_count
  json.page params[:page] || 1
end
