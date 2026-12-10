require "test_helper"

class LeadPortfolioSystemTest < ActionDispatch::SystemTestCase
  driven_by :selenium, using: :headless_firefox, screen_size: [ 390, 844 ]

  test "broker registers a lead and completes a follow-up in the browser" do
    password = "senha ficticia para teste"
    broker = create_test_user!(name: "Pessoa Corretora", email: "broker@example.test", password: password)

    visit root_path
    fill_in "E-mail", with: broker.email
    fill_in "Senha", with: password
    click_on "Entrar"
    assert_selector "h1", text: "Desempenho comercial"
    assert_selector ".site-nav .brand img"
    assert_selector ".site-nav [aria-current='page']", text: "Painel"
    within("nav") { click_on "Plantões" }
    select "Remoto", from: "Tipo de plantão"
    click_on "Iniciar plantão"
    assert_text "Plantão iniciado."
    click_on "Carteira de leads"
    assert_selector ".site-nav [aria-current='page']", text: "Carteira de leads"
    click_on "Registrar lead"
    fill_in "Nome", with: "Pessoa Fictícia"
    fill_in "Telefone", with: "82999999999"
    click_on "Registrar lead"

    assert_selector ".lead-header h1", text: "Pessoa Fictícia"
    assert_selector ".lead-stage", text: "Aguardando contato"
    assert_selector "h2", text: "Histórico comercial"
    assert_operator page.evaluate_script("document.documentElement.scrollWidth"), :<=,
      page.evaluate_script("document.documentElement.clientWidth")
    click_on "Iniciar atendimento"
    click_on "Pausar atendimento"
    assert_text "Pausado"
    click_on "Retomar atendimento"
    assert_text "Em andamento"
    select "Atendimento concluído", from: "Desfecho do atendimento"
    click_on "Encerrar atendimento"
    assert_text "Atendimentos encerrados"
    click_on "Registrar primeiro contato"
    assert_text "Primeiro contato registrado."
    select "Em conversa", from: "Etapa"
    click_on "Salvar etapa"
    assert_text "Etapa atualizada."
    assert_selector ".lead-stage", text: "Em conversa"

    select "Retomar contato", from: "Ação"
    find_field("Data").set(Date.current)
    click_on "Agendar próxima ação"
    assert_text "Próxima ação agendada."
    click_on "Concluir retorno"
    assert_text "Retorno concluído."
    assert_text "Nenhuma ação agendada"
  end
end
