require "test_helper"

class CatalogAndWikiTest < ActionDispatch::IntegrationTest
  PASSWORD = "senha ficticia de teste"

  setup do
    @manager = User.create!(name: "Gestor", email: "gestor@example.test", role: :manager, password: PASSWORD)
    @broker = User.create!(name: "Corretor", email: "corretor@example.test", password: PASSWORD)
    @other = User.create!(name: "Outra pessoa", email: "outro@example.test", password: PASSWORD)
  end

  test "manager maintains the catalog and the broker links an item without losing the original interest" do
    sign_in(@manager)
    post developments_path, params: { development: { name: "Mirante", location: "Ponta Verde",
                                                       materials_url: "https://example.test/material" } }
    item = Development.find_by!(name: "Mirante")
    assert_redirected_to development_path(item)
    patch development_path(item), params: { development: { price_range: "R$ 500 mil a R$ 700 mil" } }
    assert_redirected_to development_path(item)

    assert_no_difference "Development.count" do
      post developments_path, params: { development: { name: "Inválido", materials_url: "mailto:sales@example.test" } }
      assert_response :unprocessable_entity
      assert_select "[role=alert]", /HTTP ou HTTPS/
    end

    lead = Lead.new(name: "Pessoa Fictícia", phone: "82999999999", received_at: Time.current, development_name: "Interesse antigo")
    lead.register!(@broker)
    sign_in(@broker)
    get developments_path, params: { q: "ponta verde" }
    assert_select "a", "Mirante"
    get developments_path, params: { q: "%" }
    assert_select "a", text: "Mirante", count: 0
    get development_path(item)
    assert_select "a[href='https://example.test/material']", "Acessar materiais de venda"
    assert_select "dd", "R$ 500 mil a R$ 700 mil"
    patch development_path(item), params: { development: { name: "Alteração proibida" } }
    assert_response :forbidden

    patch link_development_lead_path(lead), params: { lead: { development_id: item.id } }
    assert_redirected_to lead_path(lead)
    follow_redirect!
    assert_select "a", "Mirante"
    assert_select "dd", "Interesse antigo"
    assert_equal @broker, lead.lead_events.find_by!(kind: "development_linked").actor

    post leads_path, params: { lead: { name: "Novo lead", phone: "82999999999", development_id: item.id } }
    assert_equal item, Lead.find_by!(name: "Novo lead").development

    sign_in(@other)
    patch link_development_lead_path(lead), params: { lead: { development_id: "" } }
    assert_response :not_found
    assert_equal item, lead.reload.development

    sign_in(@broker)
    patch link_development_lead_path(lead), params: { lead: { development_id: "" } }
    assert_redirected_to lead_path(lead)
    assert_nil lead.reload.development
    assert_equal "Interesse antigo", lead.development_name
  end

  test "manager edits procedures and brokers can find them by content but cannot write" do
    get wiki_articles_path
    assert_redirected_to new_session_path
    sign_in(@manager)
    post wiki_articles_path, params: { wiki_article: { title: "Agendar visita", category: "Visitas", body: "Confirme a disponibilidade." } }
    article = WikiArticle.find_by!(title: "Agendar visita")
    assert_redirected_to wiki_article_path(article)
    patch wiki_article_path(article), params: { wiki_article: { body: "Combine o horário com o cliente.\nConfirme na véspera." } }
    assert_redirected_to wiki_article_path(article)

    sign_in(@broker)
    get wiki_articles_path, params: { q: "VÉSPERA" }
    assert_select "a", "Agendar visita"
    get wiki_article_path(article)
    assert_select ".resource-text", /Confirme na véspera/
    assert_select "a", text: "Editar procedimento", count: 0
    patch wiki_article_path(article), params: { wiki_article: { title: "Alteração proibida" } }
    assert_response :forbidden
    post wiki_articles_path, params: { wiki_article: { title: "Outro procedimento", body: "Texto" } }
    assert_response :forbidden
  end

  private

  def sign_in(user)
    post session_path, params: { email: user.email, password: PASSWORD }
    assert_redirected_to root_path
  end
end
