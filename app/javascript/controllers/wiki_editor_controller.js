import { Controller } from "@hotwired/stimulus"

const acceptedTypes = new Set(["image/jpeg", "image/png", "image/gif", "image/webp", "application/pdf"])
const maxBytes = 10 * 1024 * 1024

export default class extends Controller {
  static targets = ["status", "submit"]
  static values = { uploadUrl: String }

  async connect() {
    this.pending = 0
    try {
      await import("trix")
    } catch {
      this.showStatus("Não foi possível carregar o editor. Recarregue a página para tentar novamente.")
    }
  }

  checkFile(event) {
    const file = event.file
    if (file.size > 0 && file.size <= maxBytes && (acceptedTypes.has(file.type) || !file.type)) return

    event.preventDefault()
    this.showStatus("Envie uma imagem JPG, PNG, GIF, WebP ou um PDF de até 10 MB.")
  }

  async upload(event) {
    const attachment = event.attachment
    if (!attachment.file) return

    this.pending += 1
    this.submitTarget.disabled = true
    this.showStatus("Enviando anexo…")

    try {
      const body = new FormData()
      body.append("file", attachment.file)
      const token = document.querySelector('meta[name="csrf-token"]')?.content
      const response = await fetch(this.uploadUrlValue, {
        method: "POST",
        body,
        headers: { "Accept": "application/json", ...(token && { "X-CSRF-Token": token }) }
      })
      const result = await response.json()
      if (!response.ok) throw new Error(result.error)

      attachment.setAttributes(result)
      this.showStatus("Anexo incluído.")
    } catch (error) {
      attachment.remove()
      this.showStatus(error instanceof SyntaxError ? "Não foi possível enviar o anexo." : error.message)
    } finally {
      this.pending -= 1
      this.submitTarget.disabled = this.pending > 0
    }
  }

  showStatus(message) {
    this.statusTarget.textContent = message
    this.statusTarget.hidden = false
  }
}
