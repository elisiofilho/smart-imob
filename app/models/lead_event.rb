class LeadEvent < ApplicationRecord
  LABELS = {
    "registered" => "Lead registrado",
    "assigned" => "Responsável alterado",
    "sdr_handoff" => "Lead preparado e transferido ao corretor",
    "development_linked" => "Vínculo do empreendimento alterado",
    "first_contact" => "Primeiro contato",
    "stage_changed" => "Etapa alterada",
    "follow_up_scheduled" => "Próxima ação agendada",
    "follow_up_completed" => "Retorno concluído"
  }.freeze

  belongs_to :lead
  belongs_to :actor, class_name: "User"
  belongs_to :assignee, class_name: "User", optional: true
  validates :kind, inclusion: { in: LABELS.keys }
  validates :occurred_at, presence: true
end
