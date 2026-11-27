local colors = require("colors")
local menu = 'osascript "$CONFIG_DIR/plugins/altserver_menu.applescript"'

local altserver = sbar.add("item", "widgets.altserver", {
  position = "left", drawing = false, updates = true, update_freq = 3,
  width = 28, padding_left = 3, padding_right = 3,
  icon = { drawing = false }, label = { drawing = false },
  background = {
    drawing = true, color = colors.transparent, border_width = 0,
    image = {
      string = "app.com.rileytestut.AltServer", drawing = true, scale = 0.65,
      border_width = 0, corner_radius = 0,
    },
  },
  click_script = menu .. " click",
})

altserver:subscribe({ "routine", "forced", "system_woke" }, function()
  sbar.exec("pgrep -x AltServer >/dev/null && " .. menu .. " >/dev/null 2>&1", function(_, code)
    altserver:set({ drawing = code == 0 })
  end)
end)
