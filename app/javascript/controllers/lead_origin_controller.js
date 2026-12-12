import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["select", "other", "details"]

  connect() {
    this.toggleOther()
  }

  toggleOther() {
    const isOther = this.selectTarget.value === "Outro"
    this.otherTarget.hidden = !isOther
    this.detailsTarget.required = isOther
    this.detailsTarget.disabled = !isOther
  }
}
