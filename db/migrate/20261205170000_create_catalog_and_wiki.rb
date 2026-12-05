class CreateCatalogAndWiki < ActiveRecord::Migration[8.1]
  def change
    create_table :developments do |t|
      t.string :name, null: false
      t.string :location
      t.string :unit_types
      t.string :price_range
      t.string :delivery_forecast
      t.text :materials_url
      t.text :notes
      t.timestamps
    end

    create_table :wiki_articles do |t|
      t.string :title, null: false
      t.string :category
      t.text :body, null: false
      t.timestamps
    end

    add_reference :leads, :development, foreign_key: true
  end
end
