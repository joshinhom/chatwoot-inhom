json.id resource.id
json.name resource.name
json.external_link resource.external_link
json.status resource.status
json.created_at resource.created_at.to_i
json.assistant do
  json.partial! 'custom/api/v1/models/captain/assistant', resource: resource.assistant
end
