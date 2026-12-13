return unless Rails.env.development?

DEV_PASSWORD = "password123"
DEMO_SOCIETY_CODE = "demo"

PlatformAdmin.find_or_create_by!(email: "platform@sahakari.test") do |admin|
  admin.name = "Platform Admin"
  admin.password = DEV_PASSWORD
end

unless Society.exists?(code: DEMO_SOCIETY_CODE)
  onboarding = SocietyOnboarding.new(
    society_params: { name: "Demo Sahakari Society", code: DEMO_SOCIETY_CODE, books_start_date: Date.new(2026, 4, 1) },
    admin_username: "admin"
  ).call
  onboarding.admin.update!(password: DEV_PASSWORD)
end

puts "Platform admin: platform@sahakari.test / #{DEV_PASSWORD}"
puts "Society staff:  society code '#{DEMO_SOCIETY_CODE}', username 'admin' / #{DEV_PASSWORD} (must change password on first sign-in)"
