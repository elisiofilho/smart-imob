require "test_helper"

class AccessTest < ActionDispatch::IntegrationTest
  PASSWORD = "senha ficticia de teste"

  setup do
    @team = Team.create!(name: "Maison")
    @manager = create_test_user!(name: "Pessoa Gestora", email: "gestor@example.test", role: :admin, password: PASSWORD)
  end

  test "manager registers a broker and the broker can sign in but cannot manage accounts" do
    sign_in(" GESTOR@example.test ")
    assert_redirected_to root_path
    follow_redirect!
    assert_select "h1", "Desempenho comercial"

    assert_difference "User.broker.count", 1 do
      post brokers_path, params: { user: { name: "Pessoa Corretora", email: "CORRETOR@example.test",
                                             password: PASSWORD, role: "broker", team_id: @team.id,
                                             active: false } }
      assert_redirected_to brokers_path
    end
    follow_redirect!
    assert_select "td", "corretor@example.test"
    assert_select "td", "Ativa"

    delete session_path
    assert_redirected_to new_session_path
    sign_in("corretor@example.test")
    assert_redirected_to root_path
    follow_redirect!
    assert_select "h1", "Desempenho comercial"
    assert_select "nav a", text: "Corretores", count: 0

    get brokers_path
    assert_response :forbidden
    assert_no_difference "User.count" do
      post brokers_path, params: { user: { name: "Outra Pessoa", email: "outro@example.test", password: PASSWORD } }
      assert_response :forbidden
    end
  end

  test "anonymous and deactivated accounts cannot access protected pages" do
    get brokers_path
    assert_redirected_to new_session_path
    sign_in(@manager.email)
    @manager.update!(active: false)
    get root_path
    assert_redirected_to new_session_path
    sign_in(@manager.email)
    assert_response :unprocessable_entity
    assert_select "[role=alert]", "E-mail ou senha inválidos."
  end

  test "admin can revoke and restore broker access with a permanent history" do
    broker = create_test_user!(name: "Pessoa Corretora", email: "corretor@example.test", password: PASSWORD)
    shift = Shift.create!(broker: broker, mode: "remote", started_at: Time.current)
    broker_session = open_session
    broker_session.post session_path, params: { email: broker.email, password: PASSWORD }
    broker_session.patch deactivate_broker_path(broker)
    broker_session.assert_response :forbidden

    sign_in(@manager.email)
    patch deactivate_broker_path(@manager)
    assert_response :forbidden
    assert_difference "BrokerAccessEvent.count", 1 do
      patch deactivate_broker_path(broker)
      assert_redirected_to broker_path(broker)
      patch deactivate_broker_path(broker)
      assert_redirected_to broker_path(broker)
    end
    refute broker.reload.active?
    assert_equal broker, shift.reload.broker

    inactive_session = open_session
    inactive_session.post session_path, params: { email: broker.email, password: PASSWORD }
    inactive_session.assert_response :unprocessable_entity

    patch reactivate_broker_path(broker)
    assert_redirected_to broker_path(broker)
    follow_redirect!
    assert_select ".broker-access-history li", count: 2 do |entries|
      [ "Acesso reativado", "Acesso desativado" ].zip(entries).each do |action, entry|
        assert_select entry, "strong", text: action
        assert_select entry, "span", text: "Por Pessoa Gestora"
        assert_select entry, "time[datetime]", count: 1
      end
    end
    assert_equal [ false, true ], broker.broker_access_events.order(:id).pluck(:active)

    broker_session.get root_path
    broker_session.assert_redirected_to new_session_path
    broker_session.post session_path, params: { email: broker.email, password: PASSWORD }
    broker_session.assert_redirected_to root_path
    broker_session.get root_path
    broker_session.assert_response :success
  end

  test "invalid passwords and duplicate emails are rejected" do
    sign_in(@manager.email, password: "incorreta")
    assert_response :unprocessable_entity
    sign_in(@manager.email)

    assert_no_difference "User.count" do
      post brokers_path, params: { user: { name: "Pessoa", email: "nova@example.test", password: "curta" } }
      assert_response :unprocessable_entity
      assert_select "li", "Senha deve ter pelo menos 12 caracteres"

      post brokers_path, params: { user: { name: "Pessoa", email: " GESTOR@example.test ", password: PASSWORD } }
      assert_response :unprocessable_entity
      assert_select "li", "E-mail já está cadastrado"
    end
  end

  private

  def sign_in(email, password: PASSWORD)
    post session_path, params: { email: email, password: password }
  end
end
