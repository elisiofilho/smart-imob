class BrokerAccessEvent < ApplicationRecord
  belongs_to :broker, class_name: "User"
  belongs_to :actor, class_name: "User"
end
