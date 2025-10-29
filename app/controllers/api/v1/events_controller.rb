require "json-schema"
require_relative "../../../services/cache_api_client"

module Api
  module V1
    class EventsController < ApplicationController
      before_action :set_event, only: %i[update destroy show_cached]
      before_action :set_raw_data, only: %i[create update]

      SCHEMA_PATH = Rails.root.join("app/schemas/event_schema.json")

      def index
        events = Event.order(date: :asc)
        Rails.logger.info "Fetched all events, count: #{events.size}"
        render json: EventSerializer.new(events).serializable_hash
      end

      # GET /api/v1/events/:id
      def show
        event_data = CacheApiClient.find_event(params[:id])

        if event_data.present?
          Rails.logger.info "Cache HIT for event #{params[:id]}"
          render json: event_data.as_json(root: false)
        else
          begin
            event = Event.find(params[:id])
            Rails.logger.info "Cache MISS for event #{params[:id]}. Fetched from DB."
            render json: EventSerializer.new(event).serializable_hash
          rescue ActiveRecord::RecordNotFound
            Rails.logger.warn "Event not found: #{params[:id]}"
            render json: { error: I18n.t("errors.event.not_found") }, status: :not_found
          end
        end
      end

      # GET /api/v1/events/:id/cached
      def show_cached
        event_data = CacheApiClient.find_event(@event.id)

        if event_data.present?
          Rails.logger.info "Direct cache check HIT for event #{@event.id}"
          render json: event_data.as_json(root: false)
        else
          Rails.logger.warn "Direct cache check MISS for event #{@event.id}"
          render json: { error: "Event not found in external cache." }, status: :not_found
        end
      end

      # POST /api/v1/events
      def create
        return unless validate_json_schema(@raw_data)

        if Event.exists?(title: @raw_data[:title], date: @raw_data[:date])
          Rails.logger.warn "Attempted to create duplicate event: #{@raw_data[:title]} at #{@raw_data[:date]}"
          render json: { error: I18n.t("errors.event.already_exists") }, status: :conflict
          return
        end

        event = Event.new(@raw_data)
        if event.save
          Rails.logger.info "Event created: #{event.id} - #{event.title}"
          render json: EventSerializer.new(event).serializable_hash, status: :created
        else
          Rails.logger.error "Failed to create event: #{event.errors.full_messages.join(', ')}"
          render json: { errors: event.errors.full_messages }, status: :unprocessable_entity
        end
      end

      # PUT/PATCH /api/v1/events/:id
      def update
        return unless validate_json_schema(@raw_data)

        if Event.where(title: @raw_data[:title], date: @raw_data[:date])
                .where.not(id: @event.id)
                .exists?
          Rails.logger.warn "Attempted to update event #{@event.id} to duplicate: #{@raw_data[:title]} at #{@raw_data[:date]}"
          render json: { error: I18n.t("errors.event.already_exists") }, status: :conflict
          return
        end

        if @event.update(@raw_data)
          Rails.logger.info "Event updated: #{@event.id} - #{@event.title}"
          render json: EventSerializer.new(@event).serializable_hash
        else
          Rails.logger.error "Failed to update event #{@event.id}: #{@event.errors.full_messages.join(', ')}"
          render json: { errors: @event.errors.full_messages }, status: :unprocessable_entity
        end
      end

      # DELETE /api/v1/events/:id
      def destroy
        @event.destroy
        Rails.logger.info "Event destroyed: #{@event.id} - #{@event.title}"
        head :no_content
      end

      private
-
      def set_raw_data
        @raw_data = JSON.parse(request.body.read, symbolize_names: true)
      rescue JSON::ParserError
        render json: { error: "Invalid JSON format" }, status: :bad_request
      end

      def set_event
        @event = Event.find(params[:id])
      rescue ActiveRecord::RecordNotFound
        Rails.logger.warn "Event not found: #{params[:id]}"
        render json: { error: I18n.t("errors.event.not_found") }, status: :not_found
      end

      def validate_json_schema(data)
        errors = JSON::Validator.fully_validate(SCHEMA_PATH.to_s, data)
        return true if errors.empty?

        Rails.logger.warn "JSON schema validation failed: #{errors.join(', ')}"
        render json: { errors: errors }, status: :unprocessable_entity
        false
      end
    end
  end
end