import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["input", "button"]

  connect() {
    this.buttonTarget.hidden = false
  }

  toggle() {
    const showing = this.inputTarget.type === "password"
    this.inputTarget.type = showing ? "text" : "password"
    this.buttonTarget.textContent = showing ? "Ocultar senha" : "Mostrar senha"
  }
}
