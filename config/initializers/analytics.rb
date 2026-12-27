# Google Analytics 4. The measurement ID is public (it ships in the page
# source), so it lives in code with an env override rather than in secrets.
# Whether the tag actually loads is decided per request — see
# ApplicationHelper#analytics_enabled?.
Rails.application.configure do
  config.x.ga4_measurement_id = ENV.fetch("GA4_MEASUREMENT_ID", "G-0G1X7KXV97")
end
