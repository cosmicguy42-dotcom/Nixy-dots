-- =============================================================================
-- Hyprland Lua Configuration (~/.config/hypr/hyprland.lua) — Maxy Frosted Glass
-- Layout: US (QWERTY) / French (AZERTY) | macOS Squircles (rounding=15, power=4.0)
-- Synced 1:1 with ~/.config/hypr/hyprland.conf (Hyprland 0.57 Lua API)
-- =============================================================================

------------------
---- MONITORS ----
------------------
hl.monitor({
	output = "eDP-1",
	mode = "preferred",
	position = "auto",
	scale = 1.2,
})

hl.monitor({
	output = "",
	mode = "preferred",
	position = "auto",
	scale = 1.0,
})

-------------------
---- AUTOSTART ----
-------------------
local function start_kb_notify()
	hl.exec_cmd(
		[[sh -c 'pkill -f "^nc -U .*socket2\.sock"; sock="${XDG_RUNTIME_DIR:-}/hypr/${HYPRLAND_INSTANCE_SIGNATURE:-}/.socket2.sock"; [ -S "$sock" ] || exit 0; last=""; nc -U "$sock" | while IFS= read -r line; do case "$line" in activelayout\>\>*) layout="${line#*,}"; if [ "$layout" != "$last" ]; then last="$layout"; notify-send -u low -t 1500 -h string:x-dunst-stack-tag:kb-layout "Keyboard Layout" "$layout"; if [ "$layout" = "French" ]; then hyprctl switchxkblayout all 1 >/dev/null; else hyprctl switchxkblayout all 0 >/dev/null; fi; fi;; esac; done']]
	)
end

hl.on("hyprland.start", function()
	hl.exec_cmd("dbus-update-activation-environment --systemd DISPLAY HYPRLAND_INSTANCE_SIGNATURE WAYLAND_DISPLAY XDG_CURRENT_DESKTOP XDG_SESSION_TYPE")
	hl.exec_cmd("polkit-kde-agent")
	hl.exec_cmd("hypridle")
	hl.exec_cmd("hyprsunset")
	hl.exec_cmd("dunst")
	hl.exec_cmd("swww-daemon")
	hl.exec_cmd("quickshell-bar start")
	hl.exec_cmd("omarchy-wallpaper restore")
	hl.exec_cmd("wl-paste --type text --watch cliphist store")
	hl.exec_cmd("wl-paste --type image --watch cliphist store")
	hl.exec_cmd("wl-clip-persist --clipboard regular")
	start_kb_notify()
end)

hl.on("config.reloaded", function()
	start_kb_notify()
end)

-------------------------------
---- ENVIRONMENT VARIABLES ----
-------------------------------
hl.env("XCURSOR_THEME", "Bibata-Modern-Ice")
hl.env("XCURSOR_SIZE", "24")
hl.env("HYPRCURSOR_THEME", "Bibata-Modern-Ice")
hl.env("HYPRCURSOR_SIZE", "24")
hl.env("NIXOS_OZONE_WL", "1")
hl.env("GDK_BACKEND", "wayland,x11,*")
hl.env("QT_QPA_PLATFORM", "wayland;xcb")
hl.env("SDL_VIDEODRIVER", "wayland")
hl.env("CLUTTER_BACKEND", "wayland")
hl.env("XDG_CURRENT_DESKTOP", "Hyprland")
hl.env("XDG_SESSION_TYPE", "wayland")
hl.env("XDG_SESSION_DESKTOP", "Hyprland")

-----------------------
---- LOOK AND FEEL ----
-----------------------
local default_borders = {
	active_border = { colors = { "rgba(ffffff2b)", "rgba(7dc4e424)" }, angle = 45 },
	inactive_border = "rgba(ffffff12)",
}

local omarchy_ok, omarchy_colors = pcall(dofile, (os.getenv("HOME") or "") .. "/.config/hypr/omarchy-colors.lua")
if not omarchy_ok or type(omarchy_colors) ~= "table" or omarchy_colors.active_border == nil then
	omarchy_colors = default_borders
end

hl.config({
	general = {
		gaps_in = 4,
		gaps_out = 8,
		border_size = 1,

		col = omarchy_colors,

		resize_on_border = true,
		allow_tearing = false,
		layout = "dwindle",
	},

	decoration = {
		rounding = 15,
		rounding_power = 4.0,

		active_opacity = 0.93,
		inactive_opacity = 0.87,
		fullscreen_opacity = 1.0,

		shadow = {
			enabled = true,
			range = 20,
			render_power = 3,
			color = "rgba(00000066)",
		},

		blur = {
			enabled = true,
			size = 8,
			passes = 3,
			xray = false,
			vibrancy = 0.17,
			noise = 0.012,
			popups = true,
		},
	},

	animations = {
		enabled = true,
	},

	dwindle = {
		preserve_split = true,
		force_split = 2,
	},

	master = {
		new_status = "master",
	},

	scrolling = {
		fullscreen_on_one_column = true,
		column_width = 0.5,
		explicit_column_widths = "0.33333, 0.5, 0.66667",
	},

	misc = {
		force_default_wallpaper = 0,
		disable_hyprland_logo = true,
		disable_splash_rendering = true,
	},

	xwayland = {
		force_zero_scaling = true,
	},

	binds = {
		workspace_back_and_forth = false,
		allow_workspace_cycles = false,
		scroll_event_delay = 150,
	},
})

----------------
---- CURVES ----
----------------
hl.curve("smoothOut", { type = "bezier", points = { { 0.16, 1 }, { 0.3, 1 } } })
hl.curve("smoothInOut", { type = "bezier", points = { { 0.4, 0 }, { 0.2, 1 } } })
hl.curve("fluentDecel", { type = "bezier", points = { { 0.05, 0.9 }, { 0.1, 1.05 } } })
hl.curve("easeOutQuint", { type = "bezier", points = { { 0.23, 1 }, { 0.32, 1 } } })
hl.curve("easeInOutCubic", { type = "bezier", points = { { 0.65, 0.05 }, { 0.36, 1 } } })
hl.curve("linear", { type = "bezier", points = { { 0, 0 }, { 1, 1 } } })
hl.curve("almostLinear", { type = "bezier", points = { { 0.5, 0.5 }, { 0.75, 1 } } })
hl.curve("quick", { type = "bezier", points = { { 0.15, 0 }, { 0.1, 1 } } })
hl.curve("easy", { type = "spring", mass = 1, stiffness = 450, dampening = 34 })

hl.animation({ leaf = "global", enabled = true, speed = 8, bezier = "smoothOut" })
hl.animation({ leaf = "border", enabled = true, speed = 5, bezier = "smoothOut" })
hl.animation({ leaf = "windows", enabled = true, speed = 4.5, bezier = "fluentDecel", style = "popin 80%" })
hl.animation({ leaf = "windowsIn", enabled = true, speed = 4.5, spring = "easy" })
hl.animation({ leaf = "windowsOut", enabled = true, speed = 4, bezier = "smoothOut", style = "popin 85%" })
hl.animation({ leaf = "windowsMove", enabled = true, speed = 4.5, bezier = "smoothOut", style = "slide" })
hl.animation({ leaf = "fadeIn", enabled = true, speed = 4, bezier = "smoothOut" })
hl.animation({ leaf = "fadeOut", enabled = true, speed = 2.5, bezier = "easeInOutCubic" })
hl.animation({ leaf = "fade", enabled = true, speed = 4, bezier = "smoothOut" })
hl.animation({ leaf = "layers", enabled = true, speed = 4, bezier = "smoothOut", style = "fade" })
hl.animation({ leaf = "layersIn", enabled = true, speed = 4, bezier = "smoothOut", style = "fade" })
hl.animation({ leaf = "layersOut", enabled = true, speed = 3.5, bezier = "smoothInOut", style = "fade" })
hl.animation({ leaf = "fadeLayersIn", enabled = true, speed = 3.5, bezier = "smoothOut" })
hl.animation({ leaf = "fadeLayersOut", enabled = true, speed = 3, bezier = "smoothInOut" })
hl.animation({ leaf = "workspaces", enabled = true, speed = 5, spring = "easy", style = "slide" })
hl.animation({ leaf = "specialWorkspace", enabled = true, speed = 4.5, bezier = "smoothOut", style = "slide" })

---------------------------------------
---- INPUT (FR / US LAYOUT SWITCH) ----
---------------------------------------
hl.config({
	input = {
		kb_layout = "us, fr",
		kb_variant = "",
		kb_model = "",
		kb_options = "grp:alt_shift_toggle",
		kb_rules = "",
		resolve_binds_by_sym = true,
		numlock_by_default = true,

		follow_mouse = 1,
		sensitivity = 0,

		touchpad = {
			tap_to_click = true,
			natural_scroll = true,
			disable_while_typing = true,
		},
	},
})

hl.gesture({
	fingers = 3,
	direction = "horizontal",
	action = "workspace",
})

local mod = "SUPER"

-- Applications, Spotlight & Dynamic Island
hl.bind(mod .. " + Return", hl.dsp.exec_cmd("kitty"))
hl.bind(mod .. " + SHIFT + Return", hl.dsp.exec_cmd([[sh -c 'kitty --directory "$(omarchy-cmd-terminal-cwd)"']]))

-- Spotlight Launcher (US & FR Space / KP_Space / nobreakspace / U202F / AltGr parity)
hl.bind(mod .. " + Space", hl.dsp.exec_cmd([[sh -c 'quickshell-bar spotlight || omarchy-menu apps']]), { dont_inhibit = true })
hl.bind(mod .. " + KP_Space", hl.dsp.exec_cmd([[sh -c 'quickshell-bar spotlight || omarchy-menu apps']]), { dont_inhibit = true })
hl.bind(mod .. " + nobreakspace", hl.dsp.exec_cmd([[sh -c 'quickshell-bar spotlight || omarchy-menu apps']]), { dont_inhibit = true })
hl.bind(mod .. " + U202F", hl.dsp.exec_cmd([[sh -c 'quickshell-bar spotlight || omarchy-menu apps']]), { dont_inhibit = true })
hl.bind("ALT + Space", hl.dsp.exec_cmd([[sh -c 'quickshell-bar spotlight || omarchy-menu apps']]), { dont_inhibit = true })
hl.bind("ALT + KP_Space", hl.dsp.exec_cmd([[sh -c 'quickshell-bar spotlight || omarchy-menu apps']]), { dont_inhibit = true })
hl.bind("ALT + nobreakspace", hl.dsp.exec_cmd([[sh -c 'quickshell-bar spotlight || omarchy-menu apps']]), { dont_inhibit = true })
hl.bind("ALT + U202F", hl.dsp.exec_cmd([[sh -c 'quickshell-bar spotlight || omarchy-menu apps']]), { dont_inhibit = true })
hl.bind("MOD5 + Space", hl.dsp.exec_cmd([[sh -c 'quickshell-bar spotlight || omarchy-menu apps']]), { dont_inhibit = true })
hl.bind("MOD5 + nobreakspace", hl.dsp.exec_cmd([[sh -c 'quickshell-bar spotlight || omarchy-menu apps']]), { dont_inhibit = true })
hl.bind("MOD5 + U202F", hl.dsp.exec_cmd([[sh -c 'quickshell-bar spotlight || omarchy-menu apps']]), { dont_inhibit = true })

-- Maxy Control Menu (Super+Shift+Spc == Super+Shift+Space across US & FR layouts)
hl.bind(mod .. " + SHIFT + Space", hl.dsp.exec_cmd("omarchy-menu"), { dont_inhibit = true })
hl.bind(mod .. " + SHIFT + KP_Space", hl.dsp.exec_cmd("omarchy-menu"), { dont_inhibit = true })
hl.bind(mod .. " + SHIFT + nobreakspace", hl.dsp.exec_cmd("omarchy-menu"), { dont_inhibit = true })
hl.bind(mod .. " + SHIFT + U202F", hl.dsp.exec_cmd("omarchy-menu"), { dont_inhibit = true })

-- Pure #000000 Dynamic Island Hub & Dedicated Compact Popups
hl.bind(mod .. " + I", hl.dsp.exec_cmd("quickshell-bar island hub"), { dont_inhibit = true })
hl.bind(mod .. " + M", hl.dsp.exec_cmd("quickshell-bar compact sound"), { dont_inhibit = true })
hl.bind(mod .. " + W", hl.dsp.exec_cmd("quickshell-bar compact walls"), { dont_inhibit = true })
hl.bind(mod .. " + T", hl.dsp.exec_cmd("quickshell-bar compact theme"), { dont_inhibit = true })
hl.bind(mod .. " + SHIFT + N", hl.dsp.exec_cmd("quickshell-bar compact network"), { dont_inhibit = true })
hl.bind(mod .. " + SHIFT + B", hl.dsp.exec_cmd("quickshell-bar compact bt"), { dont_inhibit = true })

hl.bind(mod .. " + CTRL + T", hl.dsp.exec_cmd("kitty --class floating-btop -e btop"))
hl.bind(mod .. " + L", hl.dsp.exec_cmd("omarchy-lock"))
hl.bind(mod .. " + SHIFT + L", hl.dsp.exec_cmd("omarchy-lock"))
hl.bind(mod .. " + D", hl.dsp.exec_cmd("emacs"))
hl.bind(mod .. " + SHIFT + D", hl.dsp.exec_cmd("kitty -e emacs -nw"))
hl.bind(mod .. " + B", hl.dsp.exec_cmd("librewolf"))
hl.bind(mod .. " + N", hl.dsp.exec_cmd("spotify"))
hl.bind(mod .. " + CTRL + E", hl.dsp.exec_cmd("omarchy-emoji"), { dont_inhibit = true })
hl.bind(mod .. " + CTRL + V", hl.dsp.exec_cmd("omarchy-clipboard"), { dont_inhibit = true })
hl.bind("CTRL + ALT + K", hl.dsp.exec_cmd("omarchy-keybinds"), { dont_inhibit = true })

hl.bind(mod .. " + P", hl.dsp.exec_cmd("~/.config/rofi/powermenu.sh"), { dont_inhibit = true })
hl.bind(mod .. " + CTRL + Space", hl.dsp.exec_cmd("cycle-wallpaper"), { dont_inhibit = true })

hl.bind(mod .. " + Y", hl.dsp.exec_cmd("kitty -e yazi"))
hl.bind(mod .. " + E", hl.dsp.exec_cmd("pcmanfm-qt"))
hl.bind(mod .. " + G", hl.dsp.exec_cmd("kitty -- agy --dangerously-skip-permissions"))
hl.bind(mod .. " + CTRL + A", hl.dsp.exec_cmd("pkill orca || exec orca"), { locked = true })
hl.bind(mod .. " + SHIFT + R", hl.dsp.exec_cmd("quickshell-bar restart"))

-- System Toggles & Dunst Notifications
hl.bind(mod .. " + SHIFT + BackSpace", hl.dsp.exec_cmd("omarchy-toggle-gaps"))
hl.bind(mod .. " + CTRL + I", hl.dsp.exec_cmd("omarchy-toggle-idle"))
hl.bind(mod .. " + CTRL + N", hl.dsp.exec_cmd("omarchy-toggle-nightlight"))
hl.bind(mod .. " + comma", hl.dsp.exec_cmd("dunstctl close"))
hl.bind(mod .. " + SHIFT + comma", hl.dsp.exec_cmd("dunstctl close-all"))
hl.bind(mod .. " + CTRL + SHIFT + comma", hl.dsp.exec_cmd("omarchy-toggle-dnd"))
hl.bind(mod .. " + slash", hl.dsp.exec_cmd("omarchy-monitor-scale up"))
hl.bind(mod .. " + SHIFT + slash", hl.dsp.exec_cmd("omarchy-monitor-scale down"))

-- Audio & Media (±1% step with bottom OSD, allow when locked)
hl.bind(
	"XF86AudioRaiseVolume",
	hl.dsp.exec_cmd("omarchy-audio-volume raise"),
	{ locked = true, repeating = true }
)
hl.bind(
	"XF86AudioLowerVolume",
	hl.dsp.exec_cmd("omarchy-audio-volume lower"),
	{ locked = true, repeating = true }
)
hl.bind("XF86AudioMute", hl.dsp.exec_cmd("omarchy-audio-volume mute-toggle"), { locked = true })
hl.bind("SHIFT + XF86AudioMute", hl.dsp.exec_cmd("omarchy-audio-switch"), { locked = true })
hl.bind("XF86AudioMicMute", hl.dsp.exec_cmd("omarchy-audio-volume mic-mute"), { locked = true })

hl.bind("XF86AudioPlay", hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioPause", hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioStop", hl.dsp.exec_cmd("playerctl stop"), { locked = true })
hl.bind("XF86AudioPrev", hl.dsp.exec_cmd("playerctl previous"), { locked = true })
hl.bind("XF86AudioNext", hl.dsp.exec_cmd("playerctl next"), { locked = true })

-- Brightness (routed via bottom OSD)
hl.bind(
	"XF86MonBrightnessUp",
	hl.dsp.exec_cmd("omarchy-brightness up"),
	{ locked = true, repeating = true }
)
hl.bind(
	"XF86MonBrightnessDown",
	hl.dsp.exec_cmd("omarchy-brightness down"),
	{ locked = true, repeating = true }
)
hl.bind(
	"XF86KbdBrightnessUp",
	hl.dsp.exec_cmd("omarchy-brightness --kbd up"),
	{ locked = true, repeating = true }
)
hl.bind(
	"XF86KbdBrightnessDown",
	hl.dsp.exec_cmd("omarchy-brightness --kbd down"),
	{ locked = true, repeating = true }
)

-- Close Window
hl.bind(mod .. " + Q", hl.dsp.window.close())
hl.bind(mod .. " + SHIFT + Q", hl.dsp.window.close())

-- Focus Windows / Columns
hl.bind(mod .. " + left", hl.dsp.focus({ direction = "left" }))
hl.bind(mod .. " + down", hl.dsp.focus({ direction = "down" }))
hl.bind(mod .. " + up", hl.dsp.focus({ direction = "up" }))
hl.bind(mod .. " + right", hl.dsp.focus({ direction = "right" }))
hl.bind(mod .. " + J", hl.dsp.focus({ direction = "left" }))
hl.bind(mod .. " + K", hl.dsp.focus({ direction = "right" }))
hl.bind(mod .. " + Home", hl.dsp.focus({ direction = "left" }))
hl.bind(mod .. " + End", hl.dsp.focus({ direction = "right" }))

-- Move Windows / Columns
hl.bind(mod .. " + SHIFT + left", hl.dsp.window.move({ direction = "left" }))
hl.bind(mod .. " + SHIFT + down", hl.dsp.window.move({ direction = "down" }))
hl.bind(mod .. " + SHIFT + up", hl.dsp.window.move({ direction = "up" }))
hl.bind(mod .. " + SHIFT + right", hl.dsp.window.move({ direction = "right" }))
hl.bind(mod .. " + SHIFT + J", hl.dsp.window.move({ direction = "left" }))
hl.bind(mod .. " + SHIFT + K", hl.dsp.window.move({ direction = "right" }))
hl.bind(mod .. " + CTRL + Home", hl.dsp.window.move({ direction = "left" }))
hl.bind(mod .. " + CTRL + End", hl.dsp.window.move({ direction = "right" }))

-- Move Window to Workspace Up/Down
hl.bind(mod .. " + SHIFT + I", hl.dsp.window.move({ workspace = "r+1" }))
hl.bind(mod .. " + SHIFT + U", hl.dsp.window.move({ workspace = "r-1" }))
hl.bind(mod .. " + CTRL + Page_Down", hl.dsp.window.move({ workspace = "r+1" }))
hl.bind(mod .. " + CTRL + Page_Up", hl.dsp.window.move({ workspace = "r-1" }))
hl.bind(mod .. " + CTRL + U", hl.dsp.window.move({ workspace = "r+1" }))

-- Move Window to Monitor
hl.bind(mod .. " + SHIFT + CTRL + left", hl.dsp.window.move({ monitor = "l" }))
hl.bind(mod .. " + SHIFT + CTRL + down", hl.dsp.window.move({ monitor = "d" }))
hl.bind(mod .. " + SHIFT + CTRL + up", hl.dsp.window.move({ monitor = "u" }))
hl.bind(mod .. " + SHIFT + CTRL + right", hl.dsp.window.move({ monitor = "r" }))
hl.bind(mod .. " + SHIFT + CTRL + H", hl.dsp.window.move({ monitor = "l" }))
hl.bind(mod .. " + SHIFT + CTRL + J", hl.dsp.window.move({ monitor = "d" }))
hl.bind(mod .. " + SHIFT + CTRL + K", hl.dsp.window.move({ monitor = "u" }))
hl.bind(mod .. " + SHIFT + CTRL + L", hl.dsp.window.move({ monitor = "r" }))

-- Focus Workspaces Up/Down & Previous
hl.bind(mod .. " + Page_Down", hl.dsp.focus({ workspace = "r+1" }))
hl.bind(mod .. " + Page_Up", hl.dsp.focus({ workspace = "r-1" }))
hl.bind(mod .. " + U", hl.dsp.focus({ workspace = "r-1" }))
hl.bind(mod .. " + Tab", hl.dsp.focus({ workspace = "previous" }))
hl.bind(mod .. " + O", hl.dsp.exec_cmd("omarchy-window-pop"))
hl.bind(mod .. " + S", hl.dsp.workspace.toggle_special("magic"))
hl.bind(mod .. " + SHIFT + G", function()
	local win = hl.get_active_window()
	if win and win.workspace and win.workspace.name == "special:magic" then
		hl.dispatch(hl.dsp.window.move({ workspace = "r+0" }))
	else
		hl.dispatch(hl.dsp.window.move({ workspace = "special:magic" }))
	end
end)

-- Mouse Wheel Navigation
hl.bind(mod .. " + mouse_down", hl.dsp.focus({ workspace = "r+1" }))
hl.bind(mod .. " + mouse_up", hl.dsp.focus({ workspace = "r-1" }))
hl.bind(mod .. " + CTRL + mouse_down", hl.dsp.window.move({ workspace = "r+1" }))
hl.bind(mod .. " + CTRL + mouse_up", hl.dsp.window.move({ workspace = "r-1" }))

hl.bind(mod .. " + mouse_right", hl.dsp.focus({ direction = "right" }))
hl.bind(mod .. " + mouse_left", hl.dsp.focus({ direction = "left" }))
hl.bind(mod .. " + CTRL + mouse_right", hl.dsp.window.move({ direction = "right" }))
hl.bind(mod .. " + CTRL + mouse_left", hl.dsp.window.move({ direction = "left" }))

hl.bind(mod .. " + SHIFT + mouse_down", hl.dsp.focus({ direction = "right" }))
hl.bind(mod .. " + SHIFT + mouse_up", hl.dsp.focus({ direction = "left" }))
hl.bind(mod .. " + CTRL + SHIFT + mouse_down", hl.dsp.window.move({ direction = "right" }))
hl.bind(mod .. " + CTRL + SHIFT + mouse_up", hl.dsp.window.move({ direction = "left" }))

-- Mouse Drag & Resize
hl.bind(mod .. " + mouse:272", hl.dsp.window.drag(), { mouse = true })
hl.bind(mod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })

-- French AZERTY & US QWERTY Number Row Workspaces (1-10)
local azerty_keys = {
	"ampersand", -- 1
	"eacute", -- 2
	"quotedbl", -- 3
	"apostrophe", -- 4
	"parenleft", -- 5
	"minus", -- 6
	"egrave", -- 7
	"underscore", -- 8
	"ccedilla", -- 9
	"agrave", -- 10 (0)
}

for i, key in ipairs(azerty_keys) do
	local num_key = tostring(i % 10)
	hl.bind(mod .. " + " .. key, hl.dsp.focus({ workspace = i }))
	hl.bind(mod .. " + " .. num_key, hl.dsp.focus({ workspace = i }))
	hl.bind(mod .. " + SHIFT + " .. key, hl.dsp.window.move({ workspace = i }))
	hl.bind(mod .. " + SHIFT + " .. num_key, hl.dsp.window.move({ workspace = i }))
end

-- Switch Keyboard Layout (FR <-> US) with Mod+BackSpace (in addition to Alt+Shift)
hl.bind(mod .. " + BackSpace", hl.dsp.exec_cmd("hyprctl switchxkblayout all next"))

-- Sizing, Fullscreen, Floating & Layout
hl.bind(mod .. " + F", hl.dsp.window.float({ action = "toggle" }))
hl.bind(mod .. " + CTRL + M", hl.dsp.window.fullscreen({ mode = "maximized" }))
hl.bind(mod .. " + SHIFT + F", hl.dsp.window.fullscreen({ mode = "fullscreen" }))
hl.bind(mod .. " + CTRL + F", hl.dsp.window.fullscreen({ mode = "maximized" }))
hl.bind(mod .. " + C", hl.dsp.window.center())
hl.bind(mod .. " + V", hl.dsp.window.float({ action = "toggle" }))
hl.bind(mod .. " + SHIFT + V", hl.dsp.window.cycle_next({ floating = true }))
hl.bind(mod .. " + period", hl.dsp.window.pseudo())
hl.bind(mod .. " + SHIFT + parenright", hl.dsp.window.resize({ x = -50, y = 0, relative = true }))
hl.bind(mod .. " + SHIFT + equal", hl.dsp.window.resize({ x = 50, y = 0, relative = true }))
hl.bind(mod .. " + CTRL + R", hl.dsp.exec_cmd("hyprctl dispatch splitratio exact 1.0"))

-- Screenshots, OCR & Screenrecording (Omarchy pipeline + 75% keyboard region binds)
hl.bind("Print", hl.dsp.exec_cmd("omarchy-screenshot smart"))
hl.bind("SHIFT + Print", hl.dsp.exec_cmd("omarchy-screenshot full"))
hl.bind(mod .. " + Print", hl.dsp.exec_cmd("omarchy-screenshot full"))
hl.bind("CTRL + Print", hl.dsp.exec_cmd("omarchy-screenshot window"))
hl.bind(mod .. " + SHIFT + S", hl.dsp.exec_cmd("omarchy-screenshot smart"))
hl.bind(mod .. " + CTRL + S", hl.dsp.exec_cmd("omarchy-screenshot smart"))
hl.bind(mod .. " + CTRL + Print", hl.dsp.exec_cmd("omarchy-ocr"))
hl.bind(mod .. " + SHIFT + C", hl.dsp.exec_cmd("hyprpicker -a"))
hl.bind(mod .. " + CTRL + SHIFT + Print", hl.dsp.exec_cmd("hyprpicker -a"))
hl.bind("ALT + Print", hl.dsp.exec_cmd("omarchy-screenrecord region"))
hl.bind(mod .. " + SHIFT + Print", hl.dsp.exec_cmd("omarchy-screenrecord both-audio"))

-- Escape hatch, Quit & DPMS Power Off
hl.bind(mod .. " + Escape", hl.dsp.release_input_capture(), { dont_inhibit = true })
hl.bind(mod .. " + SHIFT + E", hl.dsp.exit())
hl.bind("CTRL + ALT + Delete", hl.dsp.exit())
hl.bind(mod .. " + SHIFT + P", hl.dsp.dpms("off"))

----------------------------------------
---- WINDOW AND FROSTED LAYER RULES ----
----------------------------------------

-- Ignore maximize requests from all apps
hl.window_rule({
	name = "suppress-maximize-events",
	match = { class = ".*" },
	suppress_event = "maximize",
})

-- Fix XWayland drag issues
hl.window_rule({
	name = "fix-xwayland-drags",
	match = {
		class = "^$",
		title = "^$",
		xwayland = true,
		float = true,
		fullscreen = false,
		pin = false,
	},
	no_focus = true,
})

-- Browser Picture-in-Picture floating & crisp
hl.window_rule({
	name = "browser-pip",
	match = {
		title = "^Picture[- ]in[- ]Picture$",
	},
	float = true,
	pin = true,
	keep_aspect_ratio = true,
	size = "600 338",
	opacity = "1.0 1.0",
})

-- Browsers crisp opacity (1.0 active, 0.98 inactive)
hl.window_rule({
	name = "browsers-opacity",
	match = {
		class = "(?i)(librewolf|firefox|zen|helium|chrom(e|ium)|brave|vivaldi|epiphany|qutebrowser|floorp|waterfox|thorium)",
	},
	opacity = "1.0 0.98",
})

-- Terminals use native 0.84 background alpha over compositor blur
hl.window_rule({
	name = "terminals-opacity",
	match = { class = "^(kitty|foot|footclient)$" },
	opacity = "1.0 0.96",
})

-- Krita / Media / Satty opaque (1.0)
hl.window_rule({
	name = "media-opacity",
	match = { class = "^(krita|mpv|vlc|imv|qimgv|satty|com\\.gabm\\.satty)$" },
	opacity = "1.0 1.0",
})

-- Rofi floating & borderless
hl.window_rule({
	name = "rofi-floating",
	match = { class = "(?i)^rofi$" },
	float = true,
	border_size = 0,
})

-- Floating TUI & Desktop Utility Popups (impala, nmtui, bluetui, btop, pavucontrol, etc.)
hl.window_rule({
	name = "tui-floating",
	match = { class = "^(floating-btop|floating-tui|tui\\.floating\\..*|xdg-desktop-portal-gtk|org\\.pulseaudio\\.pavucontrol|pavucontrol|\\.blueman-manager-wrapped|blueman-manager|nm-connection-editor)$" },
	float = true,
	center = true,
	size = "920 620",
})

-- Frosted glass blur on maxy-spotlight, maxy-osd, rofi, notifications (NEVER on maxy-island!)
hl.layer_rule({
	name = "frosted-glass-layers",
	match = { namespace = "^(maxy-spotlight|maxy-osd|rofi|notifications|dunst|omarchy-osd)$" },
	blur = true,
	blur_popups = true,
	ignore_alpha = 0.1,
})

hl.layer_rule({
	name = "no-anim-shell-layers",
	match = { namespace = "^(maxy-island|maxy-top-reserve|maxy-spotlight|maxy-osd|omarchy-osd|rofi|selection|notifications|dunst)$" },
	no_anim = true,
})
