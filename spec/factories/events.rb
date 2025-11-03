FactoryBot.define do
  factory :event do
    title { "Sample Event #{rand(1000)}" }
    description { "Event Description" }
    date { 1.day.from_now }
  end
end