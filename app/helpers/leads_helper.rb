module LeadsHelper
  def lead_event_details(event)
    details = event.details

    case event.kind
    when "stage_changed"
      description = "#{lead_stage_label(details.fetch("from"))} → #{lead_stage_label(details.fetch("to"))}"
      reason = details["no_progress_reason"]
      reason.present? ? "#{description} · Motivo da não evolução: #{reason}" : description
    when "development_linked"
      "#{details["previous"] || "Sem vínculo"} → #{details["development"] || "Sem vínculo"}"
    when "follow_up_scheduled", "follow_up_completed"
      "#{Lead::ACTIONS.fetch(details.fetch("action"))} · #{l(Date.iso8601(details.fetch("due_on")), format: :calendar)}"
    end
  end

  def lead_stage_label(stage)
    Lead::STAGES.fetch(stage) { Lead::LEGACY_STAGES.fetch(stage, stage.humanize) }
  end
end
