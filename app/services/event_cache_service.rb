class EventCacheService
  def initialize(session_id)
    @session_id = session_id
    @ttl = ENV.fetch("SESSION_TTL", 30).to_i.minutes
  end

  def fetch(event)
    key = cache_key(event.id)
    data = $redis.get(key)
    if data
      JSON.parse(data)
    else
      save(event)
      EventSerializer.new(event).serializable_hash
    end
  end

  def save(event)
    key = cache_key(event.id)
    $redis.set(key, EventSerializer.new(event).serializable_hash.to_json, ex: @ttl)
  end

  def delete(event)
    $redis.del(cache_key(event.id))
  end

  private

  def cache_key(event_id)
    "session:#{@session_id}:event:#{event_id}"
  end
end
