require 'rails_helper'

RSpec.describe Event, type: :model do
  describe 'validations' do
    it { should validate_presence_of(:title) }
    it { should validate_presence_of(:date) }
    it { should validate_length_of(:title).is_at_most(255) }
  end

  describe 'scopes' do
    describe '.upcoming' do
      let!(:past_event) { create(:event, date: 1.day.ago) }
      let!(:future_event1) { create(:event, date: 1.day.from_now) }
      let!(:future_event2) { create(:event, date: 2.days.from_now) }

      it 'returns only upcoming events ordered by date' do
        upcoming = Event.upcoming

        expect(upcoming).to include(future_event1, future_event2)
        expect(upcoming).not_to include(past_event)
        expect(upcoming.first).to eq(future_event1)
      end
    end
  end

  describe 'after_commit callbacks' do
    let(:valid_attributes) do
      {
        title: 'Test Event Title',
        description: 'Test Description',
        date: Time.current
      }
    end

    context 'on :create' do
      it 'sends event data to the cache service' do
        event = Event.create!(valid_attributes)

        expect(WebMock).to have_requested(:post, "http://cache_app:9292/cache/events")
                             .with(
                               body: hash_including(
                                 event_id: event.id,
                                 title: 'Test Event Title'
                               )
                             ).once
      end

      it 'handles cache service errors gracefully' do
        stub_request(:post, "http://cache_app:9292/cache/events")
          .to_raise(StandardError.new("Connection refused"))

        allow(Rails.logger).to receive(:error).and_call_original
        expect(Rails.logger).to receive(:error).with(/Failed to notify Cache Service/).and_call_original

        expect {
          Event.create!(valid_attributes)
        }.not_to raise_error
      end
    end

    context 'on :update' do
      let(:event) { create(:event) }

      it 'sends updated event data to the cache service' do
        event.update!(title: 'Updated Title')

        expect(WebMock).to have_requested(:post, "http://cache_app:9292/cache/events")
                             .with(
                               body: hash_including(
                                 event_id: event.id,
                                 title: 'Updated Title'
                               )
                             ).at_least_once
      end
    end

    context 'payload structure' do
      it 'includes all required fields' do
        event = Event.create!(valid_attributes)

        expect(WebMock).to have_requested(:post, "http://cache_app:9292/cache/events")
                             .with(
                               body: hash_including(
                                 :event_id,
                                 :title,
                                 :description,
                                 :date,
                                 :created_at,
                                 :updated_at
                               )
                             )
      end
    end
  end
end
