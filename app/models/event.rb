class Event < ApplicationRecord
  validates :title, presence: true, length: { maximum: 255 }
  validates :date, presence: true

  scope :upcoming, -> { where("date >= ?", Time.current).order(date: :asc) }
  after_commit :update_external_cache, on: [:create, :update]

  private
  def update_external_cache
    require "faraday"

    payload = {
      event_id: id,
      title: title,
      description: description,
      date: date&.iso8601,
      created_at: created_at&.iso8601,
      updated_at: updated_at&.iso8601
    }

    Faraday.post(
      "http://cache_app:9292/cache/events",
      payload.to_json,
      {"Content-Type" => "application/json"}
    )

  rescue StandardError => e
    Rails.logger.error "Failed to notify Cache Service for event #{id}: #{e.message}"
  end
end