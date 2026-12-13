namespace :platform_admin do
  desc "Create a platform admin: rake platform_admin:create NAME='Hussain' EMAIL=you@example.com [PASSWORD=...]"
  task create: :environment do
    password = ENV["PASSWORD"].presence || SecureRandom.alphanumeric(14)
    admin = PlatformAdmin.create!(name: ENV.fetch("NAME"), email: ENV.fetch("EMAIL"), password: password)
    puts "Created platform admin #{admin.email}"
    puts "Password: #{password}" unless ENV["PASSWORD"].present?
  end
end

namespace :sessions do
  desc "Delete expired and idle sessions (run daily)"
  task purge: :environment do
    Session.purge_expired!
  end
end
