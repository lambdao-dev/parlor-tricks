// See the Tailwind configuration guide for advanced usage
// https://tailwindcss.com/docs/configuration

const plugin = require("tailwindcss/plugin")
const fs = require("fs")
const path = require("path")

module.exports = {
  content: [
    "./js/**/*.js",
    "../lib/parlor_tricks_web.ex",
    "../lib/parlor_tricks_web/**/*.*ex"
  ],
  theme: {
    extend: {
      colors: {
        brand: "#FD4F00",
        // Per-game themes: set by a data-theme attribute, see app.css
        theme: {
          bg: "rgb(var(--theme-bg) / <alpha-value>)",
          panel: "rgb(var(--theme-panel) / <alpha-value>)",
          border: "rgb(var(--theme-border) / <alpha-value>)",
          text: "rgb(var(--theme-text) / <alpha-value>)",
          muted: "rgb(var(--theme-muted) / <alpha-value>)",
          accent: "rgb(var(--theme-accent) / <alpha-value>)",
          "accent-soft": "rgb(var(--theme-accent-soft) / <alpha-value>)",
          "accent-text": "rgb(var(--theme-accent-text) / <alpha-value>)",
        }
      },
      keyframes: {
        "turn-pulse": {
          "0%, 100%": {boxShadow: "0 0 0 0 rgb(var(--theme-accent) / 0.6)"},
          "50%": {boxShadow: "0 0 0 8px rgb(var(--theme-accent) / 0)"}
        },
        "trick-won": {
          "0%": {transform: "scale(0.96)", boxShadow: "0 0 0 0 rgb(var(--theme-accent) / 0.9)"},
          "30%": {transform: "scale(1.02)", boxShadow: "0 0 0 10px rgb(var(--theme-accent) / 0.25)"},
          "100%": {transform: "scale(1)", boxShadow: "0 0 0 0 rgb(var(--theme-accent) / 0)"}
        }
      },
      animation: {
        "turn-pulse": "turn-pulse 1.6s ease-in-out infinite",
        "trick-won": "trick-won 1.2s ease-out 1"
      }
    },
  },
  plugins: [
    require("@tailwindcss/forms"),
    // Allows prefixing tailwind classes with LiveView classes to add rules
    // only when LiveView classes are applied, for example:
    //
    //     <div class="phx-click-loading:animate-ping">
    //
    plugin(({addVariant}) => addVariant("phx-click-loading", [".phx-click-loading&", ".phx-click-loading &"])),
    plugin(({addVariant}) => addVariant("phx-submit-loading", [".phx-submit-loading&", ".phx-submit-loading &"])),
    plugin(({addVariant}) => addVariant("phx-change-loading", [".phx-change-loading&", ".phx-change-loading &"])),

    // Embeds Heroicons (https://heroicons.com) into your app.css bundle
    // See your `CoreComponents.icon/1` for more information.
    //
    plugin(function({matchComponents, theme}) {
      let iconsDir = path.join(__dirname, "../deps/heroicons/optimized")
      let values = {}
      let icons = [
        ["", "/24/outline"],
        ["-solid", "/24/solid"],
        ["-mini", "/20/solid"],
        ["-micro", "/16/solid"]
      ]
      icons.forEach(([suffix, dir]) => {
        fs.readdirSync(path.join(iconsDir, dir)).forEach(file => {
          let name = path.basename(file, ".svg") + suffix
          values[name] = {name, fullPath: path.join(iconsDir, dir, file)}
        })
      })
      matchComponents({
        "hero": ({name, fullPath}) => {
          let content = fs.readFileSync(fullPath).toString().replace(/\r?\n|\r/g, "")
          let size = theme("spacing.6")
          if (name.endsWith("-mini")) {
            size = theme("spacing.5")
          } else if (name.endsWith("-micro")) {
            size = theme("spacing.4")
          }
          return {
            [`--hero-${name}`]: `url('data:image/svg+xml;utf8,${content}')`,
            "-webkit-mask": `var(--hero-${name})`,
            "mask": `var(--hero-${name})`,
            "mask-repeat": "no-repeat",
            "background-color": "currentColor",
            "vertical-align": "middle",
            "display": "inline-block",
            "width": size,
            "height": size
          }
        }
      }, {values})
    })
  ]
}
