json.payload do
  json.array! @inboxes do |inbox|
    json.id inbox.id
    json.name inbox.name
    json.channel_type inbox.channel_type
  end
end
json.meta do
  json.total_count @inboxes.total_count
  json.page params[:page] || 1
end
