import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static values = { period: Number }

  connect() {
    if (!new URLSearchParams(window.location.search).has("screen")) return
    this.refreshTimer = window.setInterval(() => window.location.reload(), this.periodValue)
  }

  disconnect() {
    window.clearInterval(this.refreshTimer)
  }
}
