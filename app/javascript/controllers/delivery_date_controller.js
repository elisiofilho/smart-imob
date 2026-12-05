import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["delivered", "date"]

  connect() {
    this.toggle()
  }

  toggle() {
    this.dateTarget.disabled = this.deliveredTarget.checked
  }
}
