require "test_helper"

class LeadPortfolioTest < ActionDispatch::IntegrationTest
  PASSWORD = "senha ficticia de teste"

  setup do
    @broker = create_test_user!(name: "Corretor A", email: "a@example.test", role: :broker, password: PASSWORD)
    @other = create_test_user!(name: "Corretor B", email: "b@example.test", role: :broker, password: PASSWORD)
    @manager = create_test_user!(name: "Gestor", email: "manager@example.test", role: :manager, password: PASSWORD)
  end

  test "broker registers and moves a lead while the manager can inspect the history" do
    travel_to Time.zone.local(2026, 12, 5, 11, 0) do
      sign_in(@broker)
      get new_lead_path
      assert_response :success
      assert_select "label", text: "Origem"
      Lead::ORIGINS.each { |origin| assert_select "select[name='lead[origin]'] option", text: origin }
      assert_difference "Lead.count" do
        post leads_path, params: { lead: { name: "Pessoa fictícia", phone: "82999999999",
                                          origin: "Instagram - Campanha", received_at: "2026-12-04T09:00", assignee_id: @other.id } }
      end
      lead = Lead.find_by!(name: "Pessoa fictícia")
      assert_redirected_to lead_path(lead)
      assert_equal "Instagram - Campanha", lead.origin
      assert_equal @broker, lead.assignee
      assert_equal Time.zone.local(2026, 12, 4, 9), lead.received_at
      assert_equal Time.current, lead.created_at

      patch change_stage_lead_path(lead), params: { stage: "conversation", occurred_at: "2026-12-04T10:00" }
      assert_redirected_to lead_path(lead)
      assert_not lead.lead_events.exists?(kind: "first_contact")
      post first_contact_lead_path(lead), params: { occurred_at: "2026-12-04T09:30" }
      assert_redirected_to lead_path(lead)
      contact = lead.lead_events.find_by!(kind: "first_contact")
      assert_equal Time.zone.local(2026, 12, 4, 9, 30), contact.occurred_at
      assert_equal Time.current, contact.created_at

      patch schedule_follow_up_lead_path(lead), params: { next_action: "unknown", next_action_on: "2026-12-05" }
      assert_nil lead.reload.next_action
      patch schedule_follow_up_lead_path(lead), params: { next_action: "follow_up", next_action_on: "2026-12-04" }
      stale_event = lead.lead_events.find_by!(kind: "follow_up_scheduled")
      get leads_path(queue: "overdue")
      assert_select "a", "Pessoa fictícia"

      patch schedule_follow_up_lead_path(lead), params: { next_action: "confirm_visit", next_action_on: "2026-12-05" }
      current_event = lead.lead_events.where(kind: "follow_up_scheduled").order(:id).last
      get leads_path(queue: "today")
      assert_select "a", "Pessoa fictícia"
      post complete_follow_up_lead_path(lead), params: { event_id: stale_event.id }
      assert_equal "confirm_visit", lead.reload.next_action
      post complete_follow_up_lead_path(lead), params: { event_id: current_event.id }
      assert_nil lead.reload.next_action

      sign_in(@other)
      get lead_path(lead)
      assert_response :not_found
      post first_contact_lead_path(lead)
      assert_response :not_found
      patch assign_lead_path(lead), params: { assignee_id: @other.id }
      assert_response :forbidden

      sign_in(@manager)
      get lead_path(lead)
      assert_response :success
      assert_select ".lead-summary dd", text: "Instagram - Campanha"
      assert_select "strong", text: "Retorno concluído"
      assert_select "strong", text: "Primeiro contato"
      assert_select ".lead-management h2", count: 0
      assert_select ".lead-management-options details.lead-time > summary", text: "Alterar responsável · Corretor A"
      assert_select ".lead-management-options details.lead-time:not([open]) select[name='assignee_id']", count: 1
      patch assign_lead_path(lead), params: { assignee_id: @other.id }
      assert_redirected_to lead_path(lead)
      assert_equal @other, lead.reload.assignee
      assert_equal @manager, lead.lead_events.find_by!(kind: "assigned").actor
      sign_in(@broker)
      get lead_path(lead)
      assert_response :not_found
    end
  end

  test "lead registration derives the team from the responsible user and does not offer team selection" do
    supervisor = create_test_user!(name: "Supervisora", email: "supervisor@example.test", role: :supervisor, password: PASSWORD)
    sign_in(supervisor)

    get new_lead_path
    assert_response :success
    assert_select "select[name='lead[team_id]']", count: 0
    assert_select "label", text: "Responsável"

    assert_difference "Lead.count" do
      post leads_path, params: { lead: { name: "Lead do time", phone: "82988887777", assignee_id: @broker.id,
                                        team_id: @other.team_id } }
    end
    lead = Lead.find_by!(name: "Lead do time")
    assert_equal @broker, lead.assignee
    assert_equal @broker.team, lead.team
  end

  test "lead origin accepts custom text when other is selected" do
    sign_in(@broker)
    post leads_path, params: { lead: { name: "Lead de origem livre", phone: "82977776666", origin: "Outro",
                                      origin_details: "Feira de imóveis", received_at: "" } }

    lead = Lead.find_by!(name: "Lead de origem livre")
    assert_equal "Feira de imóveis", lead.origin
    assert_redirected_to lead_path(lead)

    post leads_path, params: { lead: { name: "Lead sem detalhe", phone: "82966665555", origin: "Outro",
                                      origin_details: "", received_at: "" } }
    assert_response :unprocessable_entity
    assert_select "ul.alert li", text: "Origem descreva a origem selecionada como Outro"
    assert_not Lead.exists?(name: "Lead sem detalhe")
  end

  test "admin and manager can filter leads by responsible user within their access scope" do
    admin = create_test_user!(name: "Admin", email: "admin@example.test", role: :admin, password: PASSWORD)
    supervisor = create_test_user!(name: "Supervisora", email: "supervisor-filter@example.test", role: :supervisor, password: PASSWORD)
    another_team = Team.create!(name: "Outro time")
    outside_user = create_test_user!(name: "Corretora externa", email: "external@example.test", role: :broker,
                                     team: another_team, password: PASSWORD)
    lead_for_broker = Lead.new(name: "Lead do corretor", phone: "82911111111", assignee: @broker,
                               team: @broker.team, received_at: Time.current)
    lead_for_broker.register!(@broker)
    lead_for_other_team = Lead.new(name: "Lead externo", phone: "82922222222", assignee: outside_user,
                                   team: another_team, received_at: Time.current)
    lead_for_other_team.register!(outside_user)

    sign_in(admin)
    get leads_path(assignee_id: outside_user.id)
    assert_response :success
    assert_select "select[name='assignee_id'] option", text: "Corretora externa"
    assert_select ".lead-list h2 a", text: "Lead externo"
    assert_select ".lead-list h2 a", text: "Lead do corretor", count: 0

    sign_in(supervisor)
    get leads_path(assignee_id: outside_user.id)
    assert_response :success
    assert_select ".lead-list h2 a", text: "Lead externo"
    assert_select ".lead-list h2 a", text: "Lead do corretor", count: 0

    sign_in(@manager)
    get leads_path(assignee_id: outside_user.id)
    assert_response :success
    assert_select "select[name='assignee_id'] option", text: "Corretora externa", count: 0
    assert_select ".lead-list h2 a", text: "Lead do corretor"
    assert_select ".lead-list h2 a", text: "Lead externo", count: 0

    sign_in(@broker)
    get leads_path(assignee_id: outside_user.id)
    assert_response :success
    assert_select "select[name='assignee_id']", count: 0
    assert_select ".lead-list h2 a", text: "Lead do corretor"
    assert_select ".lead-list h2 a", text: "Lead externo", count: 0
  end

  private

  def sign_in(user)
    post session_path, params: { email: user.email, password: PASSWORD }
    assert_redirected_to root_path
  end
end
