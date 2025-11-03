class CacheApiClient
  CACHE_BASE_URL = 'http://cache_app:9292/cache/events'

  def self.find_event(event_id)
    response = Faraday.get("#{CACHE_BASE_URL}/#{event_id}")

    case response.status
    when 200
      JSON.parse(response.body, symbolize_names: true)
    when 404
      nil
    else
      Rails.logger.warn "Cache Service returned status #{response.status}. Falling back to DB."
      nil
    end
  rescue Faraday::ConnectionFailed, Faraday::TimeoutError
    Rails.logger.warn "Cache Service is unreachable. Falling back to DB."
    nil
  end
end