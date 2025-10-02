class EventSerializer
  include JSONAPI::Serializer

  attributes :id, :title, :description, :date, :created_at, :updated_at
end
