class AddOriginToLeads < ActiveRecord::Migration[8.1]
  def change
    add_column :leads, :origin, :string
  end
end
