require "test_helper"

class OperationsTest < ActionDispatch::IntegrationTest
  PASSWORD = "senha ficticia de teste"

  setup do
    @broker = user("Ana", :broker)
    @other = user("Bia", :broker)
    @manager = user("Gestor", :manager)
  end

  test "two brokers start shifts and the manager sees live presence across periods" do
    travel_to Time.zone.local(2026, 12, 5, 10) do
      sign_in(@broker)
      get shifts_path
      assert_response :success
      post shifts_path, params: { mode: "invalid" }
      assert_nil Shift.open.find_by(broker: @broker)
      post shifts_path, params: { mode: "on_site" }
      assert_redirected_to shifts_path
      assert_no_difference "Shift.count" do
        post shifts_path, params: { mode: "remote" }
      end

      sign_in(@other)
      post shifts_path, params: { mode: "remote" }
      assert_equal 2, Shift.open.count
      patch finish_shift_path(Shift.open.find_by!(broker: @broker))
      assert_response :not_found

      sign_in(@manager)
      get root_path(period: "month")
      assert_response :success
      assert_select ".dashboard-list-heading strong", "2 de 2"
      assert_select "li", /Ana.*Na imobiliária/
      assert_select "li", /Bia.*Remoto/
      post shifts_path, params: { mode: "remote" }
      assert_response :forbidden

      sign_in(@other)
      patch finish_shift_path(Shift.open.find_by!(broker: @other))
      assert_redirected_to shifts_path

      sign_in(@manager)
      get root_path(period: "week")
      assert_select ".dashboard-list-heading strong", "1 de 2"
      assert_select "li", /Bia.*Encerrou hoje/
    end
  end

  test "service pauses exclude time and dashboard counts distinct milestones and prior leads" do
    travel_to Time.zone.local(2026, 12, 4, 9) do
      @prior = register("Lead anterior")
    end

    travel_to Time.zone.local(2026, 12, 5, 10) do
      lead = register("Lead de hoje")
      sign_in(@broker)
      assert_no_difference "ServiceSession.count" do
        post lead_service_sessions_path(lead)
      end
      post shifts_path, params: { mode: "remote" }
      shift = Shift.open.find_by!(broker: @broker)
      post lead_service_sessions_path(lead)
      current = shift.service_sessions.open.first!
      follow_redirect!
      assert_select "h2", "Atendimento"

      assert_no_difference "ServiceSession.count" do
        post lead_service_sessions_path(@prior)
      end
      patch finish_shift_path(shift)
      assert_nil shift.reload.ended_at
      assert_not lead.lead_events.exists?(kind: "first_contact")

      travel 2.minutes
      patch pause_lead_service_session_path(lead, current)
      assert_nil current.reload.active_since
      travel 3.minutes
      patch resume_lead_service_session_path(lead, current)
      travel 1.minute
      patch finish_lead_service_session_path(lead, current), params: { outcome: "completed" }
      assert_equal 180_000, current.reload.active_milliseconds
      assert current.ended_at?
      assert_equal "attempted_contact", lead.reload.stage

      post first_contact_lead_path(lead)
      %w[visit_scheduled conversation visit_scheduled].each do |stage|
        patch change_stage_lead_path(lead), params: { stage: stage }
      end
      sign_in(@manager)
      get root_path
      assert_response :success
      assert_select ".dashboard-card", /Leads registrados no Smart Imob\s*1/
      assert_select "a", "De dias anteriores sem contato (1)"
      assert_select ".dashboard-table th", "Visitas agendadas"
      assert_select ".dashboard-table tbody td", "00:03:00"
      assert_select ".dashboard-table tbody td:nth-child(7)", "1"
      assert_select ".dashboard-table tbody td:nth-child(8)", "1"
      get leads_path(stage: "visit_scheduled")
      assert_select "a", "Lead de hoje"
      assert_select "a", text: "Lead anterior", count: 0
      get root_path(period: "week")
      assert_select ".dashboard-card", /Leads registrados no Smart Imob\s*2/
      get leads_path(queue: "awaiting_contact")
      assert_select "a", "Lead anterior"
      assert_select "a", text: "Lead de hoje", count: 0
    end
  end

  private

  def user(name, role)
    create_test_user!(name: name, email: "#{name.downcase}@example.test", role: role, password: PASSWORD)
  end

  def sign_in(user)
    post session_path, params: { email: user.email, password: PASSWORD }
    assert_redirected_to root_path
  end

  def register(name)
    Lead.new(name: name, phone: "82999999999", received_at: Time.current).tap { |lead| lead.register!(@broker) }
  end
end
