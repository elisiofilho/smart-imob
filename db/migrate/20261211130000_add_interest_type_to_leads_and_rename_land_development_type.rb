class AddInterestTypeToLeadsAndRenameLandDevelopmentType < ActiveRecord::Migration[8.1]
  def up
    add_column :leads, :interest_type, :string
    execute "UPDATE developments SET unit_types = 'Lote' WHERE unit_types = 'Terreno'"
  end

  def down
    execute "UPDATE developments SET unit_types = 'Terreno' WHERE unit_types = 'Lote'"
    remove_column :leads, :interest_type
  end
end
