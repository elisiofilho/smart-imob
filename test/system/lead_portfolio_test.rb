require "test_helper"

class LeadPortfolioSystemTest < ActionDispatch::SystemTestCase
  driven_by :selenium, using: :headless_firefox, screen_size: [ 390, 844 ]

  test "broker registers a lead and completes a follow-up in the browser" do
    password = "senha ficticia para teste"
    broker = User.create!(name: "Pessoa Corretora", email: "broker@example.test", password: password)

    visit root_path
    fill_in "E-mail", with: broker.email
    fill_in "Senha", with: password
    click_on "Entrar"
    click_on "Carteira de leads"
    click_on "Registrar lead"
    fill_in "Nome", with: "Pessoa Fictícia"
    fill_in "Telefone", with: "82999999999"
    click_on "Registrar lead"

    assert_selector "h1", text: "Pessoa Fictícia"
    click_on "Registrar primeiro contato"
    assert_text "Primeiro contato registrado."
    select "Em conversa", from: "Etapa"
    click_on "Salvar etapa"
    assert_text "Etapa atualizada."

    select "Retomar contato", from: "Ação"
    find_field("Data").set(Date.current)
    click_on "Agendar próxima ação"
    assert_text "Próxima ação agendada."
    click_on "Concluir retorno"
    assert_text "Retorno concluído."
    assert_text "Nenhuma ação agendada"
  end
end
