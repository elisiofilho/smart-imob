module LeadsHelper
  def lead_event_details(event)
    details = event.details

    case event.kind
    when "stage_changed"
      "#{Lead::STAGES.fetch(details.fetch("from"))} → #{Lead::STAGES.fetch(details.fetch("to"))}"
    when "development_linked"
      "#{details["previous"] || "Sem vínculo"} → #{details["development"] || "Sem vínculo"}"
    when "follow_up_scheduled", "follow_up_completed"
      "#{Lead::ACTIONS.fetch(details.fetch("action"))} · #{l(Date.iso8601(details.fetch("due_on")), format: :calendar)}"
    end
  end
end
