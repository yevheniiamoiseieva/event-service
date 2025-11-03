require 'rails_helper'

RSpec.describe Api::V1::EventsController, type: :controller do
  let(:event) { create(:event) }

  before do
    allow(CacheApiClient).to receive(:find_event)
  end

  describe 'GET #show' do
    context 'when data is found in the external cache' do
      let(:cached_data) do
        {
          'event_id' => event.id,
          'title' => 'Cached Title',
          'description' => 'Cached Description'
        }
      end

      before do
        allow(CacheApiClient).to receive(:find_event).with(event.id.to_s).and_return(cached_data)
      end

      it 'returns 200 OK and data from the cache' do
        get :show, params: { id: event.id }

        expect(response).to have_http_status(:ok)
        json_response = JSON.parse(response.body)
        expect(json_response['title']).to eq('Cached Title')
      end

      it 'does not query the database' do
        expect(Event).not_to receive(:find)
        get :show, params: { id: event.id }
      end

      it 'logs cache HIT' do
        allow(Rails.logger).to receive(:info).and_call_original
        expect(Rails.logger).to receive(:info).with(/Cache HIT for event/).and_call_original
        get :show, params: { id: event.id }
      end
    end

    context 'when data is NOT found in the external cache' do
      before do
        allow(CacheApiClient).to receive(:find_event).with(event.id.to_s).and_return(nil)
      end

      it 'returns 200 OK and data from the database' do
        get :show, params: { id: event.id }

        expect(response).to have_http_status(:ok)
        json_response = JSON.parse(response.body)
        expect(json_response.dig('data', 'id').to_i).to eq(event.id)
      end

      it 'logs cache MISS' do
        allow(Rails.logger).to receive(:info).and_call_original
        expect(Rails.logger).to receive(:info).with(/Cache MISS for event/).and_call_original
        get :show, params: { id: event.id }
      end
    end

    context 'when event is neither in cache nor in database' do
      before do
        allow(CacheApiClient).to receive(:find_event).with('999').and_return(nil)
      end

      it 'returns 404 Not Found' do
        get :show, params: { id: 999 }
        expect(response).to have_http_status(:not_found)
        json_response = JSON.parse(response.body)
        expect(json_response['error']).to be_present
      end

      it 'logs warning' do
        allow(Rails.logger).to receive(:warn).and_call_original
        expect(Rails.logger).to receive(:warn).with(/Event not found/).and_call_original
        get :show, params: { id: 999 }
      end
    end
  end

  describe 'GET #index' do
    before do
      Event.destroy_all
    end

    let!(:events) { create_list(:event, 3) }

    it 'returns all events ordered by date' do
      get :index

      expect(response).to have_http_status(:ok)
      json_response = JSON.parse(response.body)
      expect(json_response['data'].size).to eq(3)
    end
  end

  describe 'POST #create' do
    let(:valid_params) do
      {
        title: 'New Event',
        description: 'Event Description',
        date: 1.day.from_now.iso8601
      }
    end

    context 'with valid parameters' do
      it 'creates a new event' do
        expect {
          post :create, body: valid_params.to_json, as: :json
        }.to change(Event, :count).by(1)

        expect(response).to have_http_status(:created)
      end
    end

    context 'with duplicate event' do
      before do
        create(:event, title: valid_params[:title], date: valid_params[:date])
      end

      it 'returns 409 Conflict' do
        post :create, body: valid_params.to_json, as: :json

        expect(response).to have_http_status(:conflict)
        json_response = JSON.parse(response.body)
        expect(json_response['error']).to be_present
      end
    end

    context 'with invalid JSON' do
      it 'returns 400 Bad Request' do
        request.headers['Content-Type'] = 'application/json'
        post :create, body: 'invalid json'

        expect(response).to have_http_status(:bad_request)
      end
    end
  end

  describe 'PUT #update' do
    before do
      Event.where.not(id: [event.id]).destroy_all
    end

    let(:update_params) do
      {
        title: 'Updated Title',
        description: 'Updated Description',
        date: event.date.iso8601
      }
    end

    context 'with valid parameters' do
      it 'updates the event' do
        put :update, params: { id: event.id }, body: update_params.to_json, as: :json

        expect(response).to have_http_status(:ok)
        event.reload
        expect(event.title).to eq('Updated Title')
      end
    end

    context 'when trying to create duplicate' do
      let!(:existing_event) { create(:event, title: 'Existing Event', date: Time.parse('2025-11-04 21:49:25 UTC')) }

      it 'returns 409 Conflict' do
        duplicate_params = {
          title: existing_event.title,
          description: 'Different Description',
          date: existing_event.date.iso8601
        }

        put :update, params: { id: event.id }, body: duplicate_params.to_json, as: :json

        expect(response).to have_http_status(:conflict)
      end
    end
  end

  describe 'DELETE #destroy' do
    let!(:event_to_delete) { create(:event) }

    it 'deletes the event' do
      expect {
        delete :destroy, params: { id: event_to_delete.id }
      }.to change(Event, :count).by(-1)

      expect(response).to have_http_status(:no_content)
    end

    it 'logs the deletion' do
      allow(Rails.logger).to receive(:info).and_call_original
      expect(Rails.logger).to receive(:info).with(/Event destroyed/).and_call_original
      delete :destroy, params: { id: event_to_delete.id }
    end
  end
end