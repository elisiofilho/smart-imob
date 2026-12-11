require "test_helper"

class CatalogAndWikiTest < ActionDispatch::IntegrationTest
  PASSWORD = "senha ficticia de teste"

  setup do
    @manager = create_test_user!(name: "Gestor", email: "gestor@example.test", role: :supervisor, password: PASSWORD)
    @broker = create_test_user!(name: "Corretor", email: "corretor@example.test", password: PASSWORD)
    @other = create_test_user!(name: "Outra pessoa", email: "outro@example.test", password: PASSWORD)
  end

  test "managers maintain the gallery and brokers can view its photos" do
    sign_in(@manager)
    post developments_path, params: {
      development: { name: "Mirante", photos: [ fixture_file_upload("wiki-image.png", "image/png") ] }
    }
    item = Development.find_by!(name: "Mirante")
    assert_redirected_to item
    original = item.photos_attachments.sole

    patch development_path(item), params: {
      development: { photos: [ fixture_file_upload("wiki-image.png", "image/png") ] }
    }
    assert_redirected_to item
    assert_equal 2, item.photos_attachments.count

    patch development_path(item), params: { development: { photos: [ original.blob.signed_id ] } }
    assert_response :unprocessable_entity
    assert_equal 2, item.photos_attachments.count

    path = development_photo_path(item, original)
    delete session_path
    get path
    assert_redirected_to new_session_path

    sign_in(@broker)
    get development_path(item)
    assert_select ".development-photo-grid img", count: 2
    get path
    assert_response :success
    assert_equal "image/png", response.media_type
    assert_equal file_fixture("wiki-image.png").binread, response.body.b
    delete path
    assert_response :forbidden

    sign_in(@manager)
    delete path
    assert_redirected_to edit_development_path(item)
    get path
    assert_response :not_found
    assert_equal 1, item.photos_attachments.count
  end

  test "manager maintains the catalog and the broker links an item without losing the original interest" do
    sign_in(@manager)
    post developments_path, params: {
      development: { name: "Mirante", address: "Rua das Flores, 10", location: "Ponta Verde",
                     builder_or_owner: "Construtora Mirante", unit_types: "Apartamento",
                     delivery_on: "2028-03-10",
                     materials_links_text: "https://example.test/material\nhttps://example.test/planta\nhttps://example.test/material" }
    }
    item = Development.find_by!(name: "Mirante")
    assert_redirected_to development_path(item)
    patch development_path(item), params: { development: { price_range: "Mais de R$ 500 mil até R$ 750 mil" } }
    assert_redirected_to development_path(item)

    assert_no_difference "Development.count" do
      post developments_path, params: { development: { name: "Inválido", materials_links_text: "mailto:sales@example.test" } }
      assert_response :unprocessable_entity
      assert_select "[role=alert]", /HTTP ou HTTPS/
    end

    lead = Lead.new(name: "Pessoa Fictícia", phone: "82999999999", received_at: Time.current, development_name: "Interesse antigo")
    lead.register!(@broker)
    sign_in(@broker)
    get developments_path, params: { q: "ponta verde" }
    assert_select "a", "Mirante"
    assert_select ".resource-card-heading .resource-tag", "Apartamento"
    assert_select ".resource-list p", "Rua das Flores, 10"
    assert_select ".resource-list p", text: "Ponta Verde", count: 0
    get developments_path, params: { q: "%" }
    assert_select "a", text: "Mirante", count: 0
    get development_path(item)
    assert_select "a[href='https://example.test/material']", count: 1
    assert_select "a[href='https://example.test/planta']", count: 1
    assert_select "dd", "Mais de R$ 500 mil até R$ 750 mil"
    assert_select "dd", "Rua das Flores, 10"
    assert_select "dd", "Ponta Verde"

    item.update!(location: "https://example.test/mapa")
    get development_path(item)
    assert_select "dd a[href='https://example.test/mapa'][target='_blank']", "Abrir localização"
    assert_select "dd", "Construtora Mirante"
    assert_select "dd", "Apartamento"
    assert_includes Development::TYPES, "Lote"
    assert_not_includes Development::TYPES, "Terreno"
    assert_select "dd", "10/03/2028"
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

  test "manager can mark delivery and continue editing records with legacy options" do
    item = Development.create!(name: "Antigo")
    item.update_columns(unit_types: "Studios", price_range: "Sob consulta", delivery_forecast: "Segundo semestre")
    sign_in(@manager)
    get edit_development_path(item)
    assert_select "select[name='development[unit_types]'] option[selected]", "Studios"
    assert_select "select[name='development[price_range]'] option[selected]", "Sob consulta"

    patch development_path(item), params: { development: { unit_types: "Studios", price_range: "Sob consulta",
                                                           delivered: "1", delivery_on: "2028-03-10" } }
    assert_redirected_to development_path(item)
    assert item.reload.delivered?
    assert_nil item.delivery_on
    follow_redirect!
    assert_select "dd", "Já entregue"

    patch development_path(item), params: { development: { unit_types: "Outro", price_range: "Outro" } }
    assert_response :unprocessable_entity
    assert_select "[role=alert] li", count: 2
    assert_equal "Studios", item.reload.unit_types
  end

  test "manager edits procedures and brokers can find them by content but cannot write" do
    get wiki_articles_path
    assert_redirected_to new_session_path
    sign_in(@manager)
    post wiki_articles_path, params: { wiki_article: { title: "Agendar visita", category: "Visitas", body: "Confirme a disponibilidade." } }
    article = WikiArticle.find_by!(title: "Agendar visita")
    assert_redirected_to wiki_article_path(article)
    follow_redirect!
    assert_select ".record-footer", /Cadastrado em/
    assert_select ".record-footer time", count: 1
    travel 1.minute do
      patch wiki_article_path(article), params: { wiki_article: { body: "Combine o horário com o cliente.\nConfirme na véspera." } }
    end
    assert_redirected_to wiki_article_path(article)

    sign_in(@broker)
    get wiki_articles_path, params: { q: "VÉSPERA" }
    assert_select "a", "Agendar visita"
    assert_select ".resource-card-heading .resource-tag", "Visitas"
    get wiki_article_path(article)
    assert_select ".resource-text", /Confirme na véspera/
    assert_select ".record-footer div", /Atualizado em/
    assert_select ".record-footer time", count: 2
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
