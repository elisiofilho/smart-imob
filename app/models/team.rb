class Team < ApplicationRecord
  belongs_to :manager, class_name: "User", optional: true, inverse_of: :managed_team
  has_many :users, dependent: :nullify
  has_many :leads, dependent: :nullify

  validates :name, presence: true, uniqueness: true
  validate :manager_must_have_manager_role

  private

  def manager_must_have_manager_role
    errors.add(:manager, "deve ter o perfil de gerente") if manager && !manager.manager?
    errors.add(:manager, "deve pertencer a este time") if manager && manager.team_id != id
  end
end
