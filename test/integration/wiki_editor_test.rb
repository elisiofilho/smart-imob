require "test_helper"

class WikiEditorTest < ActionDispatch::IntegrationTest
  PASSWORD = "senha ficticia de teste"

  setup do
    @manager = create_test_user!(name: "Gestor", email: "manager@example.test", role: :supervisor, password: PASSWORD)
    @broker = create_test_user!(name: "Corretor", email: "broker@example.test", password: PASSWORD)
  end

  test "formatted content and uploaded images remain searchable and require sign-in" do
    sign_in(@manager)
    post wiki_uploads_path, params: { file: file_fixture_upload("wiki-image.png", "image/png") }
    assert_response :created
    upload = response.parsed_body

    post wiki_articles_path, params: {
      wiki_article: { title: "Roteiro", content: %(<div><strong>Confirmação</strong></div><action-text-attachment sgid="#{upload.fetch("sgid")}"></action-text-attachment>) }
    }
    article = WikiArticle.find_by!(title: "Roteiro")
    assert_redirected_to wiki_article_path(article)
    follow_redirect!
    assert_select ".trix-content strong", "Confirmação"
    assert_select ".trix-content img[src=?]", upload.fetch("url")

    delete session_path
    get upload.fetch("url")
    assert_redirected_to new_session_path

    sign_in(@broker)
    get wiki_articles_path, params: { q: "CONFIRMAÇÃO" }
    assert_select "a", "Roteiro"
    get upload.fetch("url")
    assert_response :success
    assert_equal "image/png", response.media_type
    post wiki_uploads_path, params: { file: file_fixture_upload("wiki-image.png", "image/png") }
    assert_response :forbidden
  end

  test "legacy articles remain literal and can be saved with formatting" do
    article = WikiArticle.create!(title: "Antigo", body: "Primeira linha\n<b>Texto literal</b>")
    sign_in(@manager)
    get wiki_article_path(article)
    assert_select ".resource-text", /Texto literal/
    assert_select ".resource-text b", count: 0
    get edit_wiki_article_path(article)
    assert_select "trix-editor"
    patch wiki_article_path(article), params: { wiki_article: { content: "<div><em>Nova instrução</em></div>" } }
    assert_redirected_to wiki_article_path(article)
    assert_equal "Nova instrução", article.reload.body
  end

  private

  def sign_in(user)
    post session_path, params: { email: user.email, password: PASSWORD }
    assert_redirected_to root_path
  end
end
