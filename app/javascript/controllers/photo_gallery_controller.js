import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["dialog", "image"]

  open(event) {
    if (event.metaKey || event.ctrlKey || event.shiftKey || event.altKey || !this.dialogTarget.showModal) return

    event.preventDefault()
    this.imageTarget.alt = event.currentTarget.querySelector("img").alt
    this.imageTarget.src = event.currentTarget.href
    this.dialogTarget.showModal()
  }
}
