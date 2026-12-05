require "test_helper"

class CatalogAndWikiSystemTest < ActionDispatch::SystemTestCase
  driven_by :selenium, using: :headless_firefox, screen_size: [ 390, 844 ]

  test "manager publishes materials and the broker finds them and links a development" do
    password = "senha ficticia para teste"
    manager = User.create!(name: "Gestor", email: "manager@example.test", role: :manager, password: password)
    broker = User.create!(name: "Corretor", email: "broker@example.test", password: password)

    sign_in(manager, password)
    click_on "Empreendimentos"
    click_on "Novo empreendimento"
    fill_in "Nome", with: "Residencial Mirante"
    fill_in "Localização", with: "Ponta Verde"
    click_on "Salvar empreendimento"
    assert_text "Empreendimento salvo."

    within("nav") { click_on "Wiki" }
    click_on "Novo procedimento"
    fill_in "Título", with: "Agendar visita"
    fill_in "Conteúdo", with: "Confirme o horário na véspera."
    click_on "Salvar procedimento"
    assert_text "Procedimento salvo."

    click_on "Sair"
    assert_selector "h1", text: "Acessar o Smart Imob"
    sign_in(broker, password)
    within("nav") { click_on "Wiki" }
    fill_in "Buscar por título, categoria ou conteúdo", with: "véspera"
    click_on "Buscar"
    click_on "Agendar visita"
    assert_text "Confirme o horário na véspera."

    click_on "Empreendimentos"
    fill_in "Buscar por nome ou localização", with: "Ponta Verde"
    click_on "Buscar"
    click_on "Residencial Mirante"
    assert_selector "h1", text: "Residencial Mirante"

    click_on "Carteira de leads"
    click_on "Registrar lead"
    fill_in "Nome", with: "Pessoa Fictícia"
    fill_in "Telefone", with: "82999999999"
    select "Residencial Mirante", from: "Empreendimento do catálogo"
    click_on "Registrar lead"
    assert_selector ".lead-summary a", text: "Residencial Mirante"
  end

  private

  def sign_in(user, password)
    visit new_session_path
    fill_in "E-mail", with: user.email
    fill_in "Senha", with: password
    click_on "Entrar"
    assert_selector "h1", text: "Dashboard comercial"
  end
end
