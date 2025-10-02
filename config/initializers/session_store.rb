Rails.application.config.session_store :redis_store,
                                       servers: {
                                         host: ENV.fetch("REDIS_HOST", "redis"),
                                         port: ENV.fetch("REDIS_PORT", 6379),
                                         db: ENV.fetch("REDIS_DB", 0),
                                         namespace: "session"
                                       },
                                       expire_after: ENV.fetch("SESSION_TTL", 30).to_i.minutes,
                                       key: "_event_service_session",
                                       threadsafe: false,
                                       secure: Rails.env.production?
