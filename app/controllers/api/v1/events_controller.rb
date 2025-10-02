require "json-schema"

module Api
  module V1
    class EventsController < ApplicationController
      before_action :set_event, only: %i[show update destroy show_cached]

      SCHEMA_PATH = Rails.root.join("app/schemas/event_schema.json")

      # GET /api/v1/events
      def index
        events = Event.order(date: :asc)
        Rails.logger.info "Fetched all events, count: #{events.size}"
        render json: EventSerializer.new(events).serializable_hash
      end

      # GET /api/v1/events/:id
      def show
        Rails.logger.info "Showing event #{@event.id}"
        render json: EventSerializer.new(@event).serializable_hash
      end

      # GET /api/v1/events/:id/cached
      def show_cached
        cached_event = EventCacheService.new(session.id).fetch(@event)
        Rails.logger.info "Fetched cached event #{@event.id} for session #{session.id}"
        render json: cached_event
      end

      # POST /api/v1/events
      def create
        return unless validate_json_schema(params.to_unsafe_h)

        if Event.exists?(title: event_params[:title], date: event_params[:date])
          Rails.logger.warn "Attempted to create duplicate event: #{event_params[:title]} at #{event_params[:date]}"
          render json: { error: I18n.t("errors.event.already_exists") }, status: :conflict
          return
        end

        event = Event.new(event_params)
        if event.save
          Rails.logger.info "Event created: #{event.id} - #{event.title}"
          EventCacheService.new(session.id).save(event)
          render json: EventSerializer.new(event).serializable_hash, status: :created
        else
          Rails.logger.error "Failed to create event: #{event.errors.full_messages.join(', ')}"
          render json: { errors: event.errors.full_messages }, status: :unprocessable_entity
        end
      end

      # PUT/PATCH /api/v1/events/:id
      def update
        return unless validate_json_schema(params.to_unsafe_h)

        if Event.where(title: event_params[:title], date: event_params[:date])
                .where.not(id: @event.id)
                .exists?
          Rails.logger.warn "Attempted to update event #{@event.id} to duplicate: #{event_params[:title]} at #{event_params[:date]}"
          render json: { error: I18n.t("errors.event.already_exists") }, status: :conflict
          return
        end

        if @event.update(event_params)
          Rails.logger.info "Event updated: #{@event.id} - #{@event.title}"
          EventCacheService.new(session.id).save(@event)
          render json: EventSerializer.new(@event).serializable_hash
        else
          Rails.logger.error "Failed to update event #{@event.id}: #{@event.errors.full_messages.join(', ')}"
          render json: { errors: @event.errors.full_messages }, status: :unprocessable_entity
        end
      end

      # DELETE /api/v1/events/:id
      def destroy
        EventCacheService.new(session.id).delete(@event)
        @event.destroy
        Rails.logger.info "Event destroyed: #{@event.id} - #{@event.title}"
        head :no_content
      end

      private

      def set_event
        @event = Event.find(params[:id])
      rescue ActiveRecord::RecordNotFound
        Rails.logger.warn "Event not found: #{params[:id]}"
        render json: { error: I18n.t("errors.event.not_found") }, status: :not_found
      end

      def event_params
        params.require(:event).permit(:title, :description, :date)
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
