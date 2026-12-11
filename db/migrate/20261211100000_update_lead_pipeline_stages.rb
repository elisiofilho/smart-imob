class UpdateLeadPipelineStages < ActiveRecord::Migration[8.1]
  def up
    change_column_default :leads, :stage, from: "received", to: "attempted_contact"
    execute <<~SQL
      UPDATE leads
      SET stage = CASE stage
        WHEN 'received' THEN 'attempted_contact'
        WHEN 'negotiation' THEN 'proposal_sent'
        WHEN 'lost' THEN 'no_progress'
        ELSE stage
      END
      WHERE stage IN ('received', 'negotiation', 'lost')
    SQL
  end

  def down
    raise ActiveRecord::IrreversibleMigration, "Lead stages were consolidated into the new pipeline."
  end
end
