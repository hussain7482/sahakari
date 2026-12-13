LOCAL_FRONTEND_ORIGIN = %r{\Ahttps?://(localhost|127\.0\.0\.1)(:\d+)?\z}
CORS_PREFLIGHT_CACHE_SECONDS = 10.minutes.to_i

allowed_origins = ENV.fetch("CORS_ALLOWED_ORIGINS", "").split(",").map(&:strip).reject(&:empty?)
allowed_origins << LOCAL_FRONTEND_ORIGIN if Rails.env.development?

if allowed_origins.any?
  Rails.application.config.middleware.insert_before 0, Rack::Cors do
    allow do
      origins(*allowed_origins)

      resource "*",
        headers: :any,
        methods: %i[get post put patch delete options head],
        max_age: CORS_PREFLIGHT_CACHE_SECONDS
    end
  end
end
