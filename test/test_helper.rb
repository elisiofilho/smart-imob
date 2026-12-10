ENV["RAILS_ENV"] ||= "test"
require_relative "../config/environment"
require "rails/test_help"

module ActiveSupport
  class TestCase
    # Run tests in parallel with specified workers
    parallelize(workers: :number_of_processors)

    # Setup all fixtures in test/fixtures/*.yml for all tests in alphabetical order.
    fixtures :all

    # Add more helper methods to be used by all tests here...
    def create_test_user!(**attributes)
      role = attributes.fetch(:role, :broker).to_s
      if %w[manager broker sdr].include?(role) && attributes[:team].blank? && attributes[:team_id].blank?
        attributes[:team] = (@test_team ||= Team.create!(name: "Test Team"))
      end

      user = User.create!(**attributes)
      user.team.update!(manager: user) if user.manager? && user.team&.manager_id != user.id
      user
    end
  end
end
