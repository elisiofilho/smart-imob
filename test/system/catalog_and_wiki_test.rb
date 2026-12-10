require "test_helper"

class CatalogAndWikiSystemTest < ActionDispatch::SystemTestCase
  driven_by :selenium, using: :headless_firefox, screen_size: [ 390, 844 ]

  test "manager publishes materials and the broker finds them and links a development" do
    password = "senha ficticia para teste"
    manager = create_test_user!(name: "Gestor", email: "manager@example.test", role: :manager, password: password)
    broker = create_test_user!(name: "Corretor", email: "broker@example.test", password: password)

    sign_in(manager, password)
    click_on "Empreendimentos"
    click_on "Novo empreendimento"
    fill_in "Nome", with: "Residencial Mirante"
    fill_in "Endereço", with: "Rua das Flores, 10"
    fill_in "Localização", with: "Ponta Verde"
    fill_in "Construtora ou proprietário", with: "Construtora Mirante"
    select "Apartamento", from: "Tipo do empreendimento"
    select "Mais de R$ 500 mil até R$ 750 mil", from: "Faixa de preço"
    check "Já entregue"
    assert_field "Data prevista de entrega", disabled: true
    uncheck "Já entregue"
    assert_field "Data prevista de entrega", disabled: false
    check "Já entregue"
    fill_in "Links dos materiais de venda", with: "https://example.test/folder\nhttps://example.test/planta"
    attach_file "Adicionar fotos", file_fixture("wiki-image.png")
    click_on "Salvar empreendimento"
    assert_text "Empreendimento salvo."
    assert_selector "dd", text: "Já entregue"
    assert_link "https://example.test/folder"
    assert_link "https://example.test/planta"

    within("nav") { click_on "Wiki" }
    click_on "Novo procedimento"
    fill_in "Título", with: "Agendar visita"
    editor = find("trix-editor[contenteditable]:not([contenteditable='false'])")
    editor.click
    find('trix-toolbar [data-trix-attribute="bold"]').click
    editor.send_keys("Confirme o horário na véspera.")
    bytes = File.binread(file_fixture("wiki-image.png")).bytes
    page.execute_script(<<~JS, editor, bytes)
      arguments[0].editor.insertFile(
        new File([new Uint8Array(arguments[1])], "wiki-image.png", { type: "image/png" })
      )
    JS
    assert_text "Anexo incluído."
    click_on "Salvar procedimento"
    assert_text "Procedimento salvo."

    click_on "Sair"
    assert_selector "h1", text: "Acessar o Smart Imob"
    sign_in(broker, password)
    within("nav") { click_on "Wiki" }
    fill_in "Buscar por título, categoria ou conteúdo", with: "véspera"
    click_on "Buscar"
    click_on "Agendar visita"
    assert_selector ".trix-content strong", text: "Confirme o horário na véspera."
    assert_selector ".trix-content img[alt='wiki-image.png']" do |image|
      page.evaluate_script("arguments[0].naturalWidth", image).positive?
    end

    click_on "Empreendimentos"
    fill_in "Buscar por nome ou localização", with: "Ponta Verde"
    click_on "Buscar"
    click_on "Residencial Mirante"
    assert_selector "h1", text: "Residencial Mirante"
    find(".development-photo-grid a").click
    within("dialog[open]") do
      assert_selector "img[alt='Foto 1 de Residencial Mirante']" do |image|
        page.evaluate_script(<<~JS, image)
          ((image) => {
            const { width, height } = image.getBoundingClientRect()
            return image.naturalWidth > 0 && width > innerWidth * 0.75 && height > innerHeight * 0.65
          })(arguments[0])
        JS
      end
      click_on "Fechar"
    end
    assert_no_selector "dialog[open]"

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
    assert_selector ".login-brand", text: /Maison Imobiliária/i
    click_on "Mostrar senha"
    assert_selector "input#password[type='text']"
    click_on "Ocultar senha"
    assert_selector "input#password[type='password']"
    click_on "Entrar"
    assert_selector "h1", text: "Desempenho comercial"
  end
end
