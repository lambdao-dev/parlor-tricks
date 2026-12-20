// If you want to use Phoenix channels, run `mix help phx.gen.channel`
// to get started and then uncomment the line below.
// import "./user_socket.js"

// You can include dependencies in two ways.
//
// The simplest option is to put them in assets/vendor and
// import them using relative paths:
//
//     import "../vendor/some-package.js"
//
// Alternatively, you can `npm install some-package --prefix assets` and import
// them using a path starting with the package name:
//
//     import "some-package"
//

// Include phoenix_html to handle method=PUT/DELETE in forms and buttons.
import "phoenix_html"
// Establish Phoenix Socket and LiveView configuration.
import {Socket} from "phoenix"
import {LiveSocket} from "phoenix_live_view"
import topbar from "../vendor/topbar"

const NAME_KEY = "parlor_tricks:player_name"
const BELL_KEY = "parlor_tricks:turn_bell"

// Storage can be unavailable (private browsing, blocked cookies)
function loadName() {
  try { return localStorage.getItem(NAME_KEY) || "" } catch (_e) { return "" }
}

function bellOn() {
  try { return localStorage.getItem(BELL_KEY) === "on" } catch (_e) { return false }
}

function setBell(on) {
  try { localStorage.setItem(BELL_KEY, on ? "on" : "off") } catch (_e) {}
  window.dispatchEvent(new CustomEvent("parlor_tricks:bell", {detail: {on}}))
}

// A short two-note chime, synthesised so there is no audio file to ship.
// Browsers only allow audio after a user gesture, so the context is created
// when the bell is switched on and reused afterwards.
let audioContext = null

function chime() {
  try {
    audioContext = audioContext || new (window.AudioContext || window.webkitAudioContext)()
    if (audioContext.state === "suspended") audioContext.resume()
    const now = audioContext.currentTime
    ;[[880, 0], [1318.5, 0.12]].forEach(([freq, delay]) => {
      const osc = audioContext.createOscillator()
      const gain = audioContext.createGain()
      osc.type = "sine"
      osc.frequency.value = freq
      gain.gain.setValueAtTime(0.0001, now + delay)
      gain.gain.exponentialRampToValueAtTime(0.25, now + delay + 0.02)
      gain.gain.exponentialRampToValueAtTime(0.0001, now + delay + 0.9)
      osc.connect(gain).connect(audioContext.destination)
      osc.start(now + delay)
      osc.stop(now + delay + 1)
    })
  } catch (_e) {}
}

function notify(body) {
  if (!document.hidden || !("Notification" in window) || Notification.permission !== "granted") return
  try {
    const n = new Notification("Parlor Tricks", {body, tag: "parlor-tricks-turn", renotify: true})
    n.onclick = () => { window.focus(); n.close() }
  } catch (_e) {}
}

const Hooks = {
  GamePicker: {
    mounted() {
      const input = this.el.querySelector("input")
      const list = this.el.querySelector("ul")
      let active
      const highlight = option => {
        active?.removeAttribute("aria-selected")
        active = option
        if (option) {
          option.setAttribute("aria-selected", "true")
          input.setAttribute("aria-activedescendant", option.id)
          option.scrollIntoView({block: "nearest"})
        } else {
          input.removeAttribute("aria-activedescendant")
        }
      }
      this.toggle = open => {
        this.open = open
        list.hidden = !open || !list.children.length
        input.setAttribute("aria-expanded", String(!list.hidden))
        highlight(null)
      }
      const choose = option => {
        input.value = option.textContent.trim()
        this.toggle(false)
        input.dispatchEvent(new Event("input", {bubbles: true}))
        input.blur()
      }
      input.addEventListener("focus", () => this.toggle(true))
      input.addEventListener("click", () => this.toggle(true))
      input.addEventListener("input", () => this.toggle(true))
      input.addEventListener("blur", () => this.toggle(false))
      list.addEventListener("mousedown", event => event.preventDefault())
      list.addEventListener("click", event => {
        if (event.target.matches("li")) choose(event.target)
      })
      input.addEventListener("keydown", event => {
        if (event.isComposing) return
        if (event.key === "ArrowDown" || event.key === "ArrowUp") {
          event.preventDefault()
          if (!this.open) this.toggle(true)
          const down = event.key === "ArrowDown"
          highlight(down ? active?.nextElementSibling || list.firstElementChild
                         : active?.previousElementSibling || list.lastElementChild)
        } else if (event.key === "Enter" && this.open) {
          event.preventDefault()
          if (active || list.children.length === 1) choose(active || list.firstElementChild)
        } else if (event.key === "Escape" && this.open) {
          event.preventDefault()
          this.toggle(false)
        }
      })
    },
    updated() { this.toggle(this.open) },
  },
  // The bell button: on/off is remembered in this browser
  TurnBell: {
    mounted() {
      this.render = () => this.el.setAttribute("aria-pressed", String(bellOn()))
      this.onChange = () => this.render()
      window.addEventListener("parlor_tricks:bell", this.onChange)
      this.el.addEventListener("click", () => {
        const on = !bellOn()
        setBell(on)
        if (on) {
          chime()
          if ("Notification" in window && Notification.permission === "default") {
            Notification.requestPermission()
          }
        }
      })
      this.render()
    },
    destroyed() { window.removeEventListener("parlor_tricks:bell", this.onChange) }
  },

  // The turn banner: rings the bell when your turn starts
  TurnSignal: {
    mounted() { this.yourTurn = this.el.dataset.yourTurn === "true" },
    updated() {
      const yourTurn = this.el.dataset.yourTurn === "true"
      if (yourTurn && !this.yourTurn && bellOn()) {
        chime()
        notify(this.el.dataset.label)
      }
      this.yourTurn = yourTurn
    }
  }
}

let csrfToken = document.querySelector("meta[name='csrf-token']").getAttribute("content")
let liveSocket = new LiveSocket("/live", Socket, {
  longPollFallbackMs: 2500,
  hooks: Hooks,
  params: () => ({_csrf_token: csrfToken, player_name: loadName()})
})

// Remember the player's name across rooms
window.addEventListener("phx:store_name", e => {
  try { localStorage.setItem(NAME_KEY, e.detail.name) } catch (_e) {}
})

window.addEventListener("parlor_tricks:copy", e => {
  navigator.clipboard.writeText(e.target.value || e.target.textContent)
})

// Show progress bar on live navigation and form submits
topbar.config({barColors: {0: "#29d"}, shadowColor: "rgba(0, 0, 0, .3)"})
window.addEventListener("phx:page-loading-start", _info => topbar.show(300))
window.addEventListener("phx:page-loading-stop", _info => topbar.hide())

// connect if there are any LiveViews on the page
liveSocket.connect()

// expose liveSocket on window for web console debug logs and latency simulation:
// >> liveSocket.enableDebug()
// >> liveSocket.enableLatencySim(1000)  // enabled for duration of browser session
// >> liveSocket.disableLatencySim()
window.liveSocket = liveSocket

