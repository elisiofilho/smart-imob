class ExpandDevelopmentCatalogFields < ActiveRecord::Migration[8.1]
  def change
    add_column :developments, :address, :string
    add_column :developments, :builder_or_owner, :string
    add_column :developments, :delivered, :boolean, null: false, default: false
    add_column :developments, :delivery_on, :date
    add_column :developments, :materials_links, :jsonb, null: false, default: []
    add_check_constraint :developments, "NOT delivered OR delivery_on IS NULL", name: "developments_delivery_date_when_pending"

    reversible do |direction|
      direction.up do
        execute <<~SQL
          UPDATE developments
          SET materials_links = jsonb_build_array(materials_url)
          WHERE materials_url IS NOT NULL AND btrim(materials_url) <> ''
        SQL
      end
    end
  end
end
