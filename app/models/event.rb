class Event < ApplicationRecord
  validates :title, presence: true, length: { maximum: 255 }
  validates :date, presence: true

  scope :upcoming, -> { where('date >= ?', Time.current).order(date: :asc) }
end
