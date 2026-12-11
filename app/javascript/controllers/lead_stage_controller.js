import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["select", "reason"]

  connect() {
    this.toggleReason()
  }

  toggleReason() {
    const required = this.selectTarget.value === "no_progress"
    const reasonSelect = this.reasonTarget.querySelector("select")

    this.reasonTarget.hidden = !required
    reasonSelect.required = required
    reasonSelect.disabled = !required

    if (!required) reasonSelect.value = ""
  }
}
