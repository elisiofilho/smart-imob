class WikiArticlesController < ApplicationController
  before_action :require_supervisor, except: %i[ index show ]
  before_action :load_article, only: %i[ show edit update ]

  def index
    @query = params[:q].to_s.strip
    @articles = WikiArticle.order(:title, :id)
    @articles = @articles.search(@query) if @query.present?
  end

  def show
  end

  def new
    @article = WikiArticle.new
  end

  def edit
  end

  def create
    @article = WikiArticle.new(article_params)
    save_article(:new)
  end

  def update
    @article.assign_attributes(article_params)
    save_article(:edit)
  end

  private

  def load_article
    @article = WikiArticle.find(params[:id])
  end

  def article_params
    params.expect(wiki_article: [ :title, :category, :body, :content ])
  end

  def save_article(template)
    if @article.save
      redirect_to @article, notice: "Procedimento salvo.", status: :see_other
    else
      render template, status: :unprocessable_entity
    end
  end
end
