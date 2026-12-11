require "test_helper"

class RankingsTest < ActionDispatch::IntegrationTest
  PASSWORD = "senha de ranking teste"

  test "authenticated users can view the company ranking across periods" do
    create_test_user!(name: "Ranking broker", email: "ranking@example.test", password: PASSWORD)
    post session_path, params: { email: "ranking@example.test", password: PASSWORD }
    get rankings_path
    assert_response :success
    assert_select "h1", "Ranking Comercial"
    assert_select "a", "Hoje"
    assert_select "a", "Este mês"
    assert_select "a", "Esta semana"
    assert_select "a", "Todo o histórico"
    %w[day week month all].each do |period|
      get rankings_path(period: period)
      assert_response :success
    end
  end

  test "sales, completed services, conversion and top three use the selected period" do
    travel_to Time.zone.local(2026, 12, 10, 12) do
      brokers = 4.times.map do |i|
        create_test_user!(name: "Broker #{i}", email: "broker#{i}@example.test", password: PASSWORD)
      end
      brokers.each_with_index do |broker, index|
        shift = Shift.create!(broker: broker, mode: "remote", started_at: Time.current)
        (index + 1).times do |number|
          lead = Lead.create!(name: "Lead #{index}-#{number}", phone: "8299999#{index}#{number}",
                              received_at: Time.current, assignee: broker, team: broker.team, stage: "won")
          LeadEvent.create!(lead: lead, actor: broker, assignee: broker, kind: "stage_changed",
                            occurred_at: Time.current, details: { from: "negotiation", to: "won" })
          ServiceSession.create!(lead: lead, shift: shift, started_at: Time.current,
                                 ended_at: Time.current, outcome: "completed")
        end
      end

      result = CompanyRankings.new(period: "all")
      assert_equal [ 4, 3, 2 ], result.sales_ranking.map { |row| row[:sales] }
      assert_equal "Broker 3", result.sales_ranking.first[:name]
      assert_equal 100.0, result.rows.find { |row| row[:name] == "Broker 0" }[:conversion]
      assert_equal 3, result.sales_ranking.length

      daily = CompanyRankings.new(period: "day")
      assert_equal Time.current.beginning_of_day, daily.from
      assert_equal 3, daily.sales_ranking.length
    end
  end

  test "SDR sales are not ranked and reassigned sessions are excluded" do
    travel_to Time.zone.local(2026, 12, 10, 12) do
      sdr = create_test_user!(name: "SDR", email: "sdr@example.test", role: :sdr, password: PASSWORD)
      broker = create_test_user!(name: "Broker", email: "broker@example.test", password: PASSWORD)
      lead = Lead.create!(name: "Lead", phone: "82999999999", received_at: Time.current,
                          assignee: broker, team: broker.team, stage: "won")
      LeadEvent.create!(lead: lead, actor: broker, assignee: broker, kind: "stage_changed",
                        occurred_at: Time.current, details: { to: "won" })
      shift = Shift.create!(broker: sdr, mode: "remote", started_at: Time.current)
      ServiceSession.create!(lead: lead, shift: shift, started_at: Time.current,
                             ended_at: Time.current, outcome: ServiceSession::REASSIGNED)

      result = CompanyRankings.new(period: "all")
      assert_equal [ "Broker" ], result.sales_ranking.map { |row| row[:name] }
      assert_equal [ "Broker" ], result.service_ranking.map { |row| row[:name] }
      assert_equal 0, result.rows.find { |row| row[:name] == "Broker" }[:services]
    end
  end
end
