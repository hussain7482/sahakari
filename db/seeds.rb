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

demo_society = Society.find_by!(code: DEMO_SOCIETY_CODE)
if demo_society.members.none?
  [
    { full_name: "Ramesh Patil", guardian_name: "Suresh Patil", phone: "9876543210", aadhaar_number: "123456789012", pan_number: "ABCDE1234F" },
    { full_name: "Lata Deshmukh", phone: "9123456780", nominee_name: "Asha Deshmukh", nominee_relation: "daughter" },
    { full_name: "Anil Joshi", phone: "9822011223", pincode: "411001" }
  ].each { |attributes| demo_society.members.create!(attributes) }
end
puts "Demo members:   #{demo_society.members.count}"
