---@class CustomThemeEntry
---@field id string
---@field name string
---@field colorscheme string
---@field label string
---@field background "dark"|"light"
---@field icon string
---@field family string

local M = {}

local uv = vim.uv or vim.loop
local HOME = (uv.os_homedir and uv.os_homedir()) or vim.env.HOME or vim.fn.expand("~")
local omarchy_palettes = require("custom.omarchy_palettes")

M.saved_theme_path = vim.fn.stdpath("config") .. "/lua/config/saved_theme.lua"
M.theme_json_path = vim.fn.stdpath("config") .. "/theme-state.json"

M.default_color_paths = {
  HOME .. "/.config/quickshell/colors.json",
  HOME .. "/.cache/theme/colors.json",
  HOME .. "/.config/omarchy/current/colors.json",
}
M.omarchy_colors_path = M.default_color_paths[1]
M.custom_colors_path = nil ---@type string?

M.state = {
  initialized = false,
  mode = "omarchy", ---@type "omarchy"|"manual"
  theme = "omarchy",
  colorscheme = "tokyonight-night",
  background = "dark", ---@type "dark"|"light"
  omarchy_slug = nil, ---@type string?
  omarchy_signature = nil, ---@type string?
  previewing = false,
}

M._watchers = {} ---@type table<string, { handle: userdata, real: string? }>
M._debounce_timer = nil

---Curated NixOS, Dynamic Matugen, all 25 Official Omarchy Themes & NvChad-favorite colorschemes
---@type CustomThemeEntry[]
M.themes = {
  -- Dynamic Matugen Wallpaper Theme
  { id = "matugen", name = "matugen", colorscheme = "matugen", label = "Matugen Dynamic (Wallpaper)", background = "dark", icon = "", family = "Dynamic" },

  -- Tokyo Night
  { id = "tokyonight-night", name = "tokyonight-night", colorscheme = "tokyonight-night", label = "Tokyo Night", background = "dark", icon = "", family = "Tokyo Night" },
  { id = "tokyonight-storm", name = "tokyonight-storm", colorscheme = "tokyonight-storm", label = "Tokyo Night Storm", background = "dark", icon = "", family = "Tokyo Night" },
  { id = "tokyonight-moon", name = "tokyonight-moon", colorscheme = "tokyonight-moon", label = "Tokyo Night Moon", background = "dark", icon = "", family = "Tokyo Night" },
  { id = "tokyonight-day", name = "tokyonight-day", colorscheme = "tokyonight-day", label = "Tokyo Night Day", background = "light", icon = "", family = "Tokyo Night" },

  -- Catppuccin
  { id = "catppuccin-mocha", name = "catppuccin-mocha", colorscheme = "catppuccin-mocha", label = "Catppuccin Mocha", background = "dark", icon = "", family = "Catppuccin" },
  { id = "catppuccin-macchiato", name = "catppuccin-macchiato", colorscheme = "catppuccin-macchiato", label = "Catppuccin Macchiato", background = "dark", icon = "", family = "Catppuccin" },
  { id = "catppuccin-frappe", name = "catppuccin-frappe", colorscheme = "catppuccin-frappe", label = "Catppuccin Frappe", background = "dark", icon = "", family = "Catppuccin" },
  { id = "catppuccin-latte", name = "catppuccin-latte", colorscheme = "catppuccin-latte", label = "Catppuccin Latte", background = "light", icon = "", family = "Catppuccin" },

  -- Rose Pine
  { id = "rose-pine", name = "rose-pine", colorscheme = "rose-pine", label = "Rose Pine", background = "dark", icon = "", family = "Rose Pine" },
  { id = "rose-pine-moon", name = "rose-pine-moon", colorscheme = "rose-pine-moon", label = "Rose Pine Moon", background = "dark", icon = "", family = "Rose Pine" },
  { id = "rose-pine-dawn", name = "rose-pine-dawn", colorscheme = "rose-pine-dawn", label = "Rose Pine Dawn", background = "light", icon = "", family = "Rose Pine" },

  -- Kanagawa
  { id = "kanagawa-wave", name = "kanagawa-wave", colorscheme = "kanagawa-wave", label = "Kanagawa Wave", background = "dark", icon = "", family = "Kanagawa" },
  { id = "kanagawa-dragon", name = "kanagawa-dragon", colorscheme = "kanagawa-dragon", label = "Kanagawa Dragon", background = "dark", icon = "", family = "Kanagawa" },
  { id = "kanagawa-lotus", name = "kanagawa-lotus", colorscheme = "kanagawa-lotus", label = "Kanagawa Lotus", background = "light", icon = "", family = "Kanagawa" },

  -- Gruvbox
  { id = "gruvbox", name = "gruvbox", colorscheme = "gruvbox", label = "Gruvbox Dark", background = "dark", icon = "", family = "Gruvbox" },
  { id = "gruvbox-light", name = "gruvbox", colorscheme = "gruvbox", label = "Gruvbox Light", background = "light", icon = "", family = "Gruvbox" },

  -- Everforest
  { id = "everforest", name = "everforest", colorscheme = "everforest", label = "Everforest Dark", background = "dark", icon = "", family = "Everforest" },
  { id = "everforest-light", name = "everforest", colorscheme = "everforest", label = "Everforest Light", background = "light", icon = "", family = "Everforest" },

  -- Nord & Nordic
  { id = "nord", name = "nord", colorscheme = "nord", label = "Nord", background = "dark", icon = "", family = "Nord" },
  { id = "nordic", name = "nordic", colorscheme = "nordic", label = "Nordic", background = "dark", icon = "", family = "Nord" },

  -- Classic Omarchy Plugin Specials: Oxocarbon (Matte Black), Bamboo (Osaka Jade), Monokai Pro Ristretto, Flexoki
  { id = "oxocarbon", name = "oxocarbon", colorscheme = "oxocarbon", label = "Oxocarbon (Matte Black)", background = "dark", icon = "", family = "Omarchy" },
  { id = "bamboo", name = "bamboo", colorscheme = "bamboo", label = "Bamboo (Osaka Jade)", background = "dark", icon = "", family = "Omarchy" },
  { id = "bamboo-light", name = "bamboo-light", colorscheme = "bamboo-light", label = "Bamboo Light", background = "light", icon = "", family = "Omarchy" },
  { id = "monokai-pro-ristretto", name = "monokai-pro-ristretto", colorscheme = "monokai-pro-ristretto", label = "Monokai Pro Ristretto", background = "dark", icon = "", family = "Omarchy" },
  { id = "monokai-pro", name = "monokai-pro", colorscheme = "monokai-pro", label = "Monokai Pro", background = "dark", icon = "", family = "Omarchy" },
  { id = "flexoki-dark", name = "flexoki-dark", colorscheme = "flexoki-dark", label = "Flexoki Dark", background = "dark", icon = "", family = "Flexoki" },
  { id = "flexoki-light", name = "flexoki-light", colorscheme = "flexoki-light", label = "Flexoki Light", background = "light", icon = "", family = "Flexoki" },

  -- Official Upstream Omarchy 24-Key Palette Collection (13 themes)
  { id = "afterglow", name = "afterglow", colorscheme = "afterglow", label = "Afterglow", background = "dark", icon = "", family = "Omarchy" },
  { id = "anduril-bluechip", name = "anduril-bluechip", colorscheme = "anduril-bluechip", label = "Anduril Bluechip", background = "dark", icon = "", family = "Omarchy" },
  { id = "ethereal", name = "ethereal", colorscheme = "ethereal", label = "Ethereal", background = "dark", icon = "", family = "Omarchy" },
  { id = "hackerman", name = "hackerman", colorscheme = "hackerman", label = "Hackerman", background = "dark", icon = "", family = "Omarchy" },
  { id = "jade-horse", name = "jade-horse", colorscheme = "jade-horse", label = "Jade Horse", background = "dark", icon = "", family = "Omarchy" },
  { id = "last-horizon", name = "last-horizon", colorscheme = "last-horizon", label = "Last Horizon", background = "dark", icon = "", family = "Omarchy" },
  { id = "lumon", name = "lumon", colorscheme = "lumon", label = "Lumon", background = "dark", icon = "", family = "Omarchy" },
  { id = "lupine", name = "lupine", colorscheme = "lupine", label = "Lupine", background = "light", icon = "", family = "Omarchy" },
  { id = "miasma", name = "miasma", colorscheme = "miasma", label = "Miasma", background = "dark", icon = "", family = "Omarchy" },
  { id = "solitude", name = "solitude", colorscheme = "solitude", label = "Solitude", background = "dark", icon = "", family = "Omarchy" },
  { id = "starship", name = "starship", colorscheme = "starship", label = "Starship", background = "dark", icon = "", family = "Omarchy" },
  { id = "vantablack", name = "vantablack", colorscheme = "vantablack", label = "Vantablack", background = "dark", icon = "", family = "Omarchy" },
  { id = "white", name = "white", colorscheme = "white", label = "White", background = "light", icon = "", family = "Omarchy" },

  -- Nightfox family
  { id = "carbonfox", name = "carbonfox", colorscheme = "carbonfox", label = "Carbonfox", background = "dark", icon = "", family = "Nightfox" },
  { id = "nightfox", name = "nightfox", colorscheme = "nightfox", label = "Nightfox", background = "dark", icon = "", family = "Nightfox" },
  { id = "nordfox", name = "nordfox", colorscheme = "nordfox", label = "Nordfox", background = "dark", icon = "", family = "Nightfox" },
  { id = "terafox", name = "terafox", colorscheme = "terafox", label = "Terafox", background = "dark", icon = "", family = "Nightfox" },
  { id = "dawnfox", name = "dawnfox", colorscheme = "dawnfox", label = "Dawnfox", background = "light", icon = "", family = "Nightfox" },

  -- OneDark Pro
  { id = "onedark", name = "onedark", colorscheme = "onedark", label = "OneDark", background = "dark", icon = "", family = "OneDark" },
  { id = "onedark_vivid", name = "onedark_vivid", colorscheme = "onedark_vivid", label = "OneDark Vivid", background = "dark", icon = "", family = "OneDark" },
  { id = "onedark_dark", name = "onedark_dark", colorscheme = "onedark_dark", label = "OneDark Deep", background = "dark", icon = "", family = "OneDark" },
  { id = "onelight", name = "onelight", colorscheme = "onelight", label = "OneLight", background = "light", icon = "", family = "OneDark" },
}

---All 25 official Omarchy slugs + aliases -> { colorscheme, background } lookup table
M.slug_to_theme = {
  -- Dynamic
  ["matugen"] = { colorscheme = "matugen", background = "dark" },
  ["dynamic"] = { colorscheme = "matugen", background = "dark" },

  -- 12 Classic Omarchy Themes (backed by dedicated plugins)
  ["tokyo-night"] = { colorscheme = "tokyonight-night", background = "dark" },
  ["tokyonight"] = { colorscheme = "tokyonight-night", background = "dark" },
  ["tokyonight-storm"] = { colorscheme = "tokyonight-storm", background = "dark" },
  ["tokyonight-moon"] = { colorscheme = "tokyonight-moon", background = "dark" },
  ["tokyonight-day"] = { colorscheme = "tokyonight-day", background = "light" },
  ["catppuccin"] = { colorscheme = "catppuccin-mocha", background = "dark" },
  ["catppuccin-mocha"] = { colorscheme = "catppuccin-mocha", background = "dark" },
  ["catppuccin-macchiato"] = { colorscheme = "catppuccin-macchiato", background = "dark" },
  ["catppuccin-frappe"] = { colorscheme = "catppuccin-frappe", background = "dark" },
  ["catppuccin-latte"] = { colorscheme = "catppuccin-latte", background = "light" },
  ["rose-pine"] = { colorscheme = "rose-pine", background = "dark" },
  ["rose-pine-moon"] = { colorscheme = "rose-pine-moon", background = "dark" },
  ["rose-pine-dawn"] = { colorscheme = "rose-pine-dawn", background = "light" },
  ["gruvbox"] = { colorscheme = "gruvbox", background = "dark" },
  ["gruvbox-dark"] = { colorscheme = "gruvbox", background = "dark" },
  ["gruvbox-light"] = { colorscheme = "gruvbox", background = "light" },
  ["everforest"] = { colorscheme = "everforest", background = "dark" },
  ["everforest-light"] = { colorscheme = "everforest", background = "light" },
  ["nord"] = { colorscheme = "nord", background = "dark" },
  ["nordic"] = { colorscheme = "nordic", background = "dark" },
  ["kanagawa"] = { colorscheme = "kanagawa-wave", background = "dark" },
  ["kanagawa-wave"] = { colorscheme = "kanagawa-wave", background = "dark" },
  ["kanagawa-dragon"] = { colorscheme = "kanagawa-dragon", background = "dark" },
  ["kanagawa-lotus"] = { colorscheme = "kanagawa-lotus", background = "light" },
  ["matte-black"] = { colorscheme = "oxocarbon", background = "dark" },
  ["oxocarbon"] = { colorscheme = "oxocarbon", background = "dark" },
  ["osaka-jade"] = { colorscheme = "bamboo", background = "dark" },
  ["bamboo"] = { colorscheme = "bamboo", background = "dark" },
  ["ristretto"] = { colorscheme = "monokai-pro-ristretto", background = "dark" },
  ["monokai-pro"] = { colorscheme = "monokai-pro-ristretto", background = "dark" },
  ["monokai-pro-ristretto"] = { colorscheme = "monokai-pro-ristretto", background = "dark" },
  ["flexoki-light"] = { colorscheme = "flexoki-light", background = "light" },
  ["flexoki-dark"] = { colorscheme = "flexoki-dark", background = "dark" },
  ["flexoki"] = { colorscheme = "flexoki-dark", background = "dark" },

  -- 13 Official Upstream Omarchy 24-Key Palette Themes
  ["afterglow"] = { colorscheme = "afterglow", background = "dark" },
  ["anduril-bluechip"] = { colorscheme = "anduril-bluechip", background = "dark" },
  ["ethereal"] = { colorscheme = "ethereal", background = "dark" },
  ["hackerman"] = { colorscheme = "hackerman", background = "dark" },
  ["jade-horse"] = { colorscheme = "jade-horse", background = "dark" },
  ["last-horizon"] = { colorscheme = "last-horizon", background = "dark" },
  ["lumon"] = { colorscheme = "lumon", background = "dark" },
  ["lupine"] = { colorscheme = "lupine", background = "light" },
  ["miasma"] = { colorscheme = "miasma", background = "dark" },
  ["solitude"] = { colorscheme = "solitude", background = "dark" },
  ["starship"] = { colorscheme = "starship", background = "dark" },
  ["vantablack"] = { colorscheme = "vantablack", background = "dark" },
  ["white"] = { colorscheme = "white", background = "light" },

  -- Extra aliases
  ["onedark"] = { colorscheme = "onedark", background = "dark" },
  ["nightfox"] = { colorscheme = "nightfox", background = "dark" },
  ["carbonfox"] = { colorscheme = "carbonfox", background = "dark" },
}

-- ---------------------------------------------------------------------------
-- Color Utilities for NvChad-Style Borderless Padded Telescope UI
-- ---------------------------------------------------------------------------

local function int_to_hex(n)
  if type(n) ~= "number" then
    return nil
  end
  return string.format("#%06x", n)
end

local function hex_to_rgb(hex)
  hex = (hex or "#000000"):gsub("#", "")
  if #hex ~= 6 then
    return 26, 27, 38
  end
  return tonumber(hex:sub(1, 2), 16) or 0, tonumber(hex:sub(3, 4), 16) or 0, tonumber(hex:sub(5, 6), 16) or 0
end

local function rgb_to_hex(r, g, b)
  local function clamp(v)
    return math.max(0, math.min(255, math.floor(v + 0.5)))
  end
  return string.format("#%02x%02x%02x", clamp(r), clamp(g), clamp(b))
end

local function shift_hex(hex, delta)
  local r, g, b = hex_to_rgb(hex)
  return rgb_to_hex(r + delta, g + delta, b + delta)
end

local function blend_hex(fg_hex, bg_hex, alpha)
  local r1, g1, b1 = hex_to_rgb(fg_hex)
  local r2, g2, b2 = hex_to_rgb(bg_hex)
  return rgb_to_hex(r1 * alpha + r2 * (1 - alpha), g1 * alpha + g2 * (1 - alpha), b1 * alpha + b2 * (1 - alpha))
end

local function is_hex(s)
  return type(s) == "string" and s:match("^#%x%x%x%x%x%x$") ~= nil
end

local function detect_bg_variant(bg_hex, explicit_variant)
  if explicit_variant == "light" or explicit_variant == "dark" then
    return explicit_variant
  end
  if is_hex(bg_hex) then
    local r, g, b = hex_to_rgb(bg_hex)
    local lum = 0.299 * r + 0.587 * g + 0.114 * b
    return lum > 140 and "light" or "dark"
  end
  return "dark"
end

local function hl_color(names, attr, fallback)
  for _, name in ipairs(names) do
    local ok, hl = pcall(vim.api.nvim_get_hl, 0, { name = name, link = false })
    if ok and hl and hl[attr] then
      local hex = int_to_hex(hl[attr])
      if hex then
        return hex
      end
    end
  end
  return fallback
end

---Computes & applies NvChad-style flat padded card highlights derived from the active colorscheme
function M.sync_picker_highlights()
  local is_light = vim.o.background == "light"
  local base_bg = hl_color({ "Normal", "NormalFloat" }, "bg", is_light and "#eff1f5" or "#1a1b26")
  local base_fg = hl_color({ "Normal", "NormalFloat" }, "fg", is_light and "#4c4f69" or "#c0caf5")
  local muted_fg = hl_color({ "Comment", "NonText" }, "fg", is_light and "#8c8fa1" or "#6b7089")
  local accent = hl_color({ "Function", "Special", "Directory", "Identifier" }, "fg", is_light and "#1e66f5" or "#7aa2f7")
  local green = hl_color({ "String", "DiagnosticOk" }, "fg", is_light and "#40a02b" or "#9ece6a")
  local yellow = hl_color({ "WarningMsg", "Constant" }, "fg", is_light and "#df8e1d" or "#e0af68")

  local panel_bg = is_light and shift_hex(base_bg, -10) or shift_hex(base_bg, -8)
  local prompt_bg = is_light and shift_hex(panel_bg, -10) or shift_hex(panel_bg, 14)
  local sel_bg = blend_hex(accent, panel_bg, is_light and 0.16 or 0.22)

  local set_hl = vim.api.nvim_set_hl
  set_hl(0, "NvThemeResultsNormal", { bg = panel_bg, fg = base_fg })
  set_hl(0, "NvThemeResultsBorder", { bg = panel_bg, fg = panel_bg })
  set_hl(0, "NvThemeResultsTitle", { bg = panel_bg, fg = muted_fg, italic = true })
  set_hl(0, "NvThemePromptNormal", { bg = prompt_bg, fg = base_fg })
  set_hl(0, "NvThemePromptBorder", { bg = prompt_bg, fg = prompt_bg })
  set_hl(0, "NvThemePromptTitle", { bg = accent, fg = is_light and "#ffffff" or panel_bg, bold = true })
  set_hl(0, "NvThemePromptPrefix", { bg = prompt_bg, fg = accent, bold = true })
  set_hl(0, "NvThemeSelection", { bg = sel_bg, fg = base_fg, bold = true })
  set_hl(0, "NvThemeSelectionCaret", { bg = sel_bg, fg = accent, bold = true })
  set_hl(0, "NvThemeMatching", { fg = accent, bold = true })
  set_hl(0, "NvThemeActive", { fg = green, bold = true })
  set_hl(0, "NvThemeDarkTag", { fg = muted_fg })
  set_hl(0, "NvThemeLightTag", { fg = yellow })
  set_hl(0, "NvThemeAutoTag", { fg = accent, bold = true })
end

-- ---------------------------------------------------------------------------
-- Persistence (lua/config/saved_theme.lua + theme-state.json)
-- ---------------------------------------------------------------------------

local function write_file_atomic(path, content)
  local dir = vim.fn.fnamemodify(path, ":h")
  vim.fn.mkdir(dir, "p")
  local tmp = string.format("%s.tmp.%d.%d", path, uv.os_getpid(), uv.hrtime())
  local f, err = io.open(tmp, "w")
  if not f then
    return false, err
  end
  f:write(content)
  f:flush()
  f:close()
  local ok, ren_err = uv.fs_rename(tmp, path)
  if not ok then
    pcall(os.remove, tmp)
    return false, ren_err
  end
  return true
end

function M.load_saved_state()
  if uv.fs_stat(M.saved_theme_path) then
    local ok, data = pcall(dofile, M.saved_theme_path)
    if ok and type(data) == "table" and data.mode then
      package.loaded["config.saved_theme"] = data
      return data
    end
  end

  if uv.fs_stat(M.theme_json_path) then
    local f = io.open(M.theme_json_path, "r")
    if f then
      local raw = f:read("*a")
      f:close()
      local ok, data = pcall(vim.json.decode, raw)
      if ok and type(data) == "table" and data.mode then
        return data
      end
    end
  end

  return {
    mode = "omarchy",
    theme = "omarchy",
    colorscheme = nil,
    background = nil,
  }
end

function M.save_state(data)
  local normalized = {
    mode = data.mode == "manual" and "manual" or "omarchy",
    theme = data.theme or (data.mode == "manual" and data.colorscheme or "omarchy"),
    colorscheme = data.mode == "manual" and data.colorscheme or nil,
    background = data.mode == "manual" and (data.background or "dark") or nil,
  }

  local lua_content = table.concat({
    "-- Persisted theme state managed by custom.theme_switcher (:ThemeSwitcher / <leader>th)",
    "return {",
    string.format("  mode = %q,", normalized.mode),
    string.format("  theme = %q,", normalized.theme),
    string.format("  colorscheme = %s,", normalized.colorscheme and string.format("%q", normalized.colorscheme) or "nil"),
    string.format("  background = %s,", normalized.background and string.format("%q", normalized.background) or "nil"),
    "}",
    "",
  }, "\n")

  local ok, err = write_file_atomic(M.saved_theme_path, lua_content)
  package.loaded["config.saved_theme"] = normalized

  local ok_json, encoded = pcall(vim.json.encode, normalized)
  if ok_json then
    pcall(write_file_atomic, M.theme_json_path, encoded .. "\n")
  end

  return ok, err
end

-- ---------------------------------------------------------------------------
-- 25-Theme Omarchy & Dynamic Matugen Sync + Live Watchers (vim.uv.new_fs_event)
-- ---------------------------------------------------------------------------

function M.get_watched_color_paths()
  if vim.env.OMARCHY_COLORS_JSON and vim.env.OMARCHY_COLORS_JSON ~= "" then
    return { vim.env.OMARCHY_COLORS_JSON }
  end
  if M.custom_colors_path and M.custom_colors_path ~= "" then
    return { M.custom_colors_path }
  end
  return M.default_color_paths
end

function M.get_omarchy_colors_path()
  local paths = M.get_watched_color_paths()
  return paths[1]
end

function M.set_omarchy_path(colors_json_path)
  if colors_json_path == nil or colors_json_path == "" then
    M.custom_colors_path = nil
    vim.g.matugen_colors_path = nil
    M.omarchy_colors_path = M.default_color_paths[1]
  else
    local is_default = false
    for _, p in ipairs(M.default_color_paths) do
      if p == colors_json_path then
        is_default = true
        break
      end
    end
    if is_default then
      M.custom_colors_path = nil
      vim.g.matugen_colors_path = nil
      M.omarchy_colors_path = M.default_color_paths[1]
    else
      M.custom_colors_path = colors_json_path
      vim.g.matugen_colors_path = colors_json_path
      M.omarchy_colors_path = colors_json_path
    end
  end
  M.state.omarchy_signature = nil
  if M.state.initialized then
    M.start_watcher()
  end
end

local known_curated = { matugen = true }
for _, entry in ipairs(M.themes) do
  known_curated[entry.colorscheme] = true
end

local function colorscheme_exists(name)
  if type(name) ~= "string" or name == "" then
    return false
  end
  if known_curated[name] then
    return true
  end
  local matches = vim.fn.getcompletion(name, "color")
  for _, m in ipairs(matches) do
    if m == name then
      return true
    end
  end
  return false
end

local function mtime_ns(stat)
  if not stat or not stat.mtime then
    return 0
  end
  return (stat.mtime.sec or 0) * 1e9 + (stat.mtime.nsec or 0)
end

local DYNAMIC_SCHEME_NAMES = {
  matugen = true,
  dynamic = true,
  omarchy = true,
  aether = true,
}

---Reads and resolves the newest `colors.json` across `~/.config/quickshell/colors.json`,
---`~/.cache/theme/colors.json`, and `~/.config/omarchy/current/colors.json`.
---Renders exact 24-key dark/light palettes via `colors/matugen.lua` (or `colors/<slug>.lua`)
---for all 13 palette-driven Omarchy themes, dynamic `matugen` wallpapers, and any custom
---theme whose `neovim_colorscheme` is `"matugen"`/`"omarchy"`/`"aether"` or not installed.
---@param custom_path? string
---@return { colorscheme: string, background: "dark"|"light", slug: string, display_name: string, fallback: boolean, palette_sig: string, source_path?: string }
function M.read_omarchy_colors(custom_path)
  local candidates = custom_path and { custom_path } or M.get_watched_color_paths()

  local best_raw, best_data, best_path
  local best_mtime = -1

  for _, p in ipairs(candidates) do
    local st = uv.fs_stat(p)
    if st then
      local f = io.open(p, "r")
      if f then
        local raw = f:read("*a")
        f:close()
        if raw and #vim.trim(raw) > 0 then
          local ok, data = pcall(vim.json.decode, raw)
          if ok and type(data) == "table" then
            local mt = mtime_ns(st)
            if mt > best_mtime then
              best_mtime = mt
              best_raw = raw
              best_data = data
              best_path = p
            end
          end
        end
      end
    end
  end

  if best_data then
    local data = best_data
    local candidate = type(data.neovim_colorscheme) == "string" and vim.trim(data.neovim_colorscheme) or nil
    local slug = type(data.name) == "string" and vim.trim(data.name) or nil
    local has_hex_palette = is_hex(data.bg) and is_hex(data.fg)
    local lookup = slug and M.slug_to_theme[slug] or nil
    local bg = detect_bg_variant(data.bg, data.variant or (lookup and lookup.background))

    local is_palette_slug = slug ~= nil and omarchy_palettes.builtin[slug] ~= nil
    local is_dynamic_scheme = (candidate ~= nil and DYNAMIC_SCHEME_NAMES[candidate] == true)
    local is_uninstalled_custom = has_hex_palette
      and (candidate ~= nil and candidate ~= "" and not is_dynamic_scheme and not colorscheme_exists(candidate))
      and not lookup
    local is_pure_matugen = data.dynamic == true
      or data.mode == "matugen"
      or data.source == "matugen"
      or slug == "matugen"
      or slug == "dynamic"
      or slug == "wallpaper"
      or (has_hex_palette and (not candidate or candidate == "") and not lookup)

    local resolved_cs
    if is_palette_slug then
      -- Official 24-key Omarchy theme (e.g. ethereal, hackerman, lupine, white):
      -- point matugen_colors_path at best_path so exact 24-key palette from colors.json renders!
      vim.g.matugen_colors_path = best_path
      resolved_cs = slug
    elseif is_pure_matugen or is_uninstalled_custom or (is_dynamic_scheme and has_hex_palette and not lookup) then
      -- Dynamic matugen wallpaper or custom 24-key theme without separate plugin: render via colors/matugen.lua!
      vim.g.matugen_colors_path = best_path
      resolved_cs = "matugen"
      slug = slug or "matugen"
    elseif is_dynamic_scheme and lookup then
      -- Slug is in slug_to_theme (e.g. classic theme with neovim_colorscheme="omarchy"/"matugen")
      resolved_cs = lookup.colorscheme
      if omarchy_palettes.builtin[resolved_cs] or resolved_cs == "matugen" then
        vim.g.matugen_colors_path = best_path
      elseif not M.custom_colors_path then
        vim.g.matugen_colors_path = nil
      end
    else
      if not M.custom_colors_path then
        vim.g.matugen_colors_path = nil
      end
      slug = slug or "tokyo-night"
      if slug == "ristretto" and candidate == "monokai-pro" and colorscheme_exists("monokai-pro-ristretto") then
        candidate = "monokai-pro-ristretto"
      end
      if candidate and colorscheme_exists(candidate) then
        resolved_cs = candidate
      elseif lookup and colorscheme_exists(lookup.colorscheme) then
        resolved_cs = lookup.colorscheme
      elseif candidate and M.slug_to_theme[candidate] and colorscheme_exists(M.slug_to_theme[candidate].colorscheme) then
        resolved_cs = M.slug_to_theme[candidate].colorscheme
      elseif has_hex_palette then
        vim.g.matugen_colors_path = best_path
        resolved_cs = "matugen"
      else
        resolved_cs = "tokyonight-night"
      end
    end

    local palette_sig = table.concat({
      slug or "",
      resolved_cs,
      bg,
      tostring(data.bg or ""),
      tostring(data.surface or ""),
      tostring(data.fg or ""),
      tostring(data.muted or ""),
      tostring(data.accent or ""),
      tostring(data.accent_alt or ""),
      tostring(data.urgent or ""),
    }, "|")

    return {
      colorscheme = resolved_cs,
      background = bg,
      slug = slug or resolved_cs,
      display_name = type(data.display_name) == "string" and data.display_name
        or (resolved_cs == "matugen" and "Matugen Dynamic" or (slug or resolved_cs)),
      fallback = false,
      palette_sig = palette_sig,
      source_path = best_path,
      raw = best_raw,
    }
  end

  -- Secondary fallback: theme.name in ~/.config/omarchy/current/theme.name
  local fallback_dir = vim.fn.fnamemodify(candidates[#candidates] or (HOME .. "/.config/omarchy/current/colors.json"), ":h")
  local theme_name_path = fallback_dir .. "/theme.name"
  if uv.fs_stat(theme_name_path) then
    local f = io.open(theme_name_path, "r")
    if f then
      local slug = vim.trim(f:read("*a") or "")
      f:close()
      local lookup = M.slug_to_theme[slug]
      if lookup and colorscheme_exists(lookup.colorscheme) then
        return {
          colorscheme = lookup.colorscheme,
          background = lookup.background,
          slug = slug,
          display_name = slug,
          fallback = false,
          palette_sig = slug .. "|" .. lookup.colorscheme .. "|" .. lookup.background,
          raw = slug,
        }
      end
    end
  end

  return {
    colorscheme = "tokyonight-night",
    background = "dark",
    slug = "tokyo-night",
    display_name = "Tokyo Night",
    fallback = true,
    palette_sig = "fallback|tokyonight-night|dark",
  }
end

-- ---------------------------------------------------------------------------
-- Core Colorscheme Application, Visual Contrast Guard & UI Refresh
-- ---------------------------------------------------------------------------

---Post-ColorScheme guard ensuring `Visual` and `VisualNOS` always have unmistakable
---contrast against `Normal.bg` and `CursorLine.bg` across ALL plugin & dynamic themes.
function M.ensure_visual_highlight()
  local is_light = vim.o.background == "light"
  local normal_bg = hl_color({ "Normal", "NormalFloat" }, "bg", is_light and "#eff1f5" or "#1a1b26")
  local normal_fg = hl_color({ "Normal", "NormalFloat" }, "fg", is_light and "#4c4f69" or "#c0caf5")
  local cursorline_bg = hl_color({ "CursorLine" }, "bg", nil)
  local accent = hl_color({ "Function", "Special", "Directory", "Identifier" }, "fg", is_light and "#1e66f5" or "#7aa2f7")

  local ok_vis, vis = pcall(vim.api.nvim_get_hl, 0, { name = "Visual", link = false })
  vis = ok_vis and vis or {}

  -- Respect explicit reverse-video Visual highlights if a classic colorscheme uses reverse=true
  if vis.reverse then
    return
  end

  local vis_bg = int_to_hex(vis.bg)
  local needs_boost = (not vis_bg)
    or (omarchy_palettes.rgb_distance(vis_bg, normal_bg) < 42)
    or (omarchy_palettes.lum_distance(vis_bg, normal_bg) < 24)
    or (cursorline_bg ~= nil and omarchy_palettes.rgb_distance(vis_bg, cursorline_bg) < 26)

  if needs_boost then
    local boosted_bg = omarchy_palettes.compute_visual_bg(normal_bg, cursorline_bg, accent, is_light)
    local updated = vim.tbl_extend("force", vis, { bg = boosted_bg })
    if omarchy_palettes.lum_distance(normal_fg, boosted_bg) < 65 and not updated.fg then
      updated.fg = omarchy_palettes.luminance(boosted_bg) > 138 and "#11131a" or "#f5f7ff"
    end
    vim.api.nvim_set_hl(0, "Visual", updated)
    vim.api.nvim_set_hl(0, "VisualNOS", updated)
  end
end

local function refresh_ui_components()
  pcall(M.ensure_visual_highlight)

  if package.loaded["bufferline"] then
    pcall(function()
      if type(_G.nvim_bufferline) == "function" then
        _G.nvim_bufferline()
      end
    end)
  end

  if package.loaded["lualine"] then
    pcall(function()
      require("lualine").refresh({
        place = { "statusline", "tabline", "winbar" },
      })
    end)
  end

  pcall(M.sync_picker_highlights)
end

---@param colorscheme string
---@param background? "dark"|"light"
---@param opts? { strict?: boolean }
---@return boolean, string?
function M.apply_colorscheme(colorscheme, background, opts)
  opts = opts or {}
  local bg = background == "light" and "light" or "dark"
  if vim.o.background ~= bg then
    vim.o.background = bg
  end

  local ok, err = pcall(vim.cmd.colorscheme, colorscheme)
  if not ok then
    if opts.strict then
      return false, tostring(err)
    end
    vim.o.background = "dark"
    pcall(vim.cmd.colorscheme, "tokyonight-night")
    refresh_ui_components()
    return false, tostring(err)
  end

  if colorscheme ~= "matugen" and not omarchy_palettes.builtin[colorscheme] and vim.o.background ~= bg then
    vim.o.background = bg
  end

  M.state.colorscheme = colorscheme
  M.state.background = vim.o.background == "light" and "light" or "dark"
  refresh_ui_components()
  return true
end

---@param opts? { force?: boolean, notify?: boolean }
function M.sync_omarchy(opts)
  opts = opts or {}
  local resolved = M.read_omarchy_colors()
  local sig = resolved.palette_sig

  if
    not opts.force
    and M.state.omarchy_signature == sig
    and M.state.colorscheme == resolved.colorscheme
    and vim.o.background == resolved.background
  then
    return resolved
  end

  M.state.omarchy_signature = sig
  M.state.omarchy_slug = resolved.slug
  M.apply_colorscheme(resolved.colorscheme, resolved.background)

  if opts.notify then
    local suffix = resolved.fallback and " (default fallback)" or (" (" .. resolved.display_name .. ")")
    vim.notify(" Synced to NixOS system theme: " .. resolved.colorscheme .. suffix, vim.log.levels.INFO, {
      title = "NixOS Theme Switcher",
    })
  end

  return resolved
end

local function close_handle(h)
  if h then
    pcall(function()
      h:stop()
      if not h:is_closing() then
        h:close()
      end
    end)
  end
end

function M.stop_watcher()
  for k, entry in pairs(M._watchers) do
    if entry and entry.handle then
      close_handle(entry.handle)
    end
    M._watchers[k] = nil
  end
  if M._debounce_timer then
    close_handle(M._debounce_timer)
    M._debounce_timer = nil
  end
end

local function schedule_omarchy_reload()
  if not M._debounce_timer then
    M._debounce_timer = uv.new_timer()
  end
  if not M._debounce_timer then
    return
  end
  M._debounce_timer:stop()
  M._debounce_timer:start(
    50,
    0,
    vim.schedule_wrap(function()
      M.ensure_watchers()
      if M.state.mode == "omarchy" and not M.state.previewing then
        M.sync_omarchy({ force = false, notify = false })
      end
    end)
  )
end

local function watch_directory(key, dir_path, filter_fn)
  local st = uv.fs_stat(dir_path)
  if not st then
    if M._watchers[key] then
      close_handle(M._watchers[key].handle)
      M._watchers[key] = nil
    end
    return false
  end

  local real = uv.fs_realpath(dir_path) or dir_path
  if M._watchers[key] and M._watchers[key].real == real then
    return true
  end

  if M._watchers[key] then
    close_handle(M._watchers[key].handle)
    M._watchers[key] = nil
  end

  local h = uv.new_fs_event()
  if not h then
    return false
  end

  local ok = h:start(dir_path, {}, function(err, filename)
    if not err and (not filter_fn or filter_fn(filename)) then
      schedule_omarchy_reload()
    end
  end)

  if ok == 0 then
    M._watchers[key] = { handle = h, real = real }
    return true
  end

  close_handle(h)
  return false
end

local function colors_file_filter(filename)
  return not filename or filename:find("colors") ~= nil or filename:find("theme") ~= nil or filename == "current"
end

function M.ensure_watchers()
  local paths = M.get_watched_color_paths()
  local active_keys = {}

  for idx, colors_path in ipairs(paths) do
    local target_dir = vim.fn.fnamemodify(colors_path, ":h")
    local parent_dir = vim.fn.fnamemodify(target_dir, ":h")
    local key_target = "target_" .. idx .. "_" .. target_dir
    local key_parent = "parent_" .. idx .. "_" .. parent_dir

    if watch_directory(key_target, target_dir, colors_file_filter) then
      active_keys[key_target] = true
      if vim.fn.fnamemodify(target_dir, ":t") == "current" then
        if watch_directory(key_parent, parent_dir, colors_file_filter) then
          active_keys[key_parent] = true
        end
      end
    else
      local child_name = vim.fn.fnamemodify(target_dir, ":t")
      if watch_directory(key_parent, parent_dir, function(fname)
        return not fname or fname == child_name
      end) then
        active_keys[key_parent] = true
      end
    end
  end

  for k, entry in pairs(M._watchers) do
    if not active_keys[k] then
      close_handle(entry.handle)
      M._watchers[k] = nil
    end
  end
end

function M.start_watcher()
  M.stop_watcher()
  M.ensure_watchers()
end

-- ---------------------------------------------------------------------------
-- Startup, Public API & Cycling
-- ---------------------------------------------------------------------------

function M.setup()
  local visual_guard_group = vim.api.nvim_create_augroup("nixos_visual_contrast_guard", { clear = true })
  vim.api.nvim_create_autocmd("ColorScheme", {
    group = visual_guard_group,
    desc = "Ensure Visual selection highlight always has clear contrast against Normal and CursorLine",
    callback = function()
      pcall(M.ensure_visual_highlight)
    end,
  })

  local saved = M.load_saved_state()
  if saved.mode == "manual" and saved.colorscheme then
    M.state.mode = "manual"
    M.state.theme = saved.theme or saved.colorscheme
    M.apply_colorscheme(saved.colorscheme, saved.background or "dark")
  else
    M.state.mode = "omarchy"
    M.state.theme = "omarchy"
    M.sync_omarchy({ force = true, notify = false })
  end

  M.state.initialized = true
  M.start_watcher()
end

---@param opts? { notify?: boolean }
function M.enable_omarchy_sync(opts)
  opts = opts or {}
  M.state.mode = "omarchy"
  M.state.theme = "omarchy"
  M.save_state({ mode = "omarchy", theme = "omarchy" })
  M.ensure_watchers()
  return M.sync_omarchy({ force = true, notify = opts.notify ~= false })
end

---@param target string Theme id, colorscheme name, or "omarchy"/"nixos"
---@param opts? { background?: "dark"|"light", persist?: boolean, notify?: boolean }
function M.set_theme(target, opts)
  opts = opts or {}
  if not target or target == "" or target == "omarchy" or target == "nixos" then
    if opts.persist == false then
      M.state.mode = "omarchy"
      M.state.theme = "omarchy"
      return M.sync_omarchy({ force = true, notify = opts.notify })
    end
    return M.enable_omarchy_sync({ notify = opts.notify })
  end

  local matched
  for _, entry in ipairs(M.themes) do
    if entry.id == target then
      matched = entry
      break
    end
  end
  if not matched then
    for _, entry in ipairs(M.themes) do
      if entry.colorscheme == target and (not opts.background or entry.background == opts.background) then
        matched = entry
        break
      end
    end
  end

  local cs = matched and matched.colorscheme or target
  local bg = opts.background or (matched and matched.background) or "dark"
  local theme_id = matched and matched.id or cs

  local ok, err = M.apply_colorscheme(cs, bg, { strict = true })
  if not ok then
    if opts.notify ~= false then
      vim.notify("Unknown colorscheme: " .. tostring(cs), vim.log.levels.ERROR, { title = "NixOS Theme Switcher" })
    end
    return false, err
  end

  M.state.mode = "manual"
  M.state.theme = theme_id

  if opts.persist ~= false then
    M.save_state({
      mode = "manual",
      theme = theme_id,
      colorscheme = cs,
      background = bg,
    })
  end

  if opts.notify then
    local label = matched and matched.label or cs
    vim.notify(" Theme set to " .. label .. " (" .. bg .. ")", vim.log.levels.INFO, {
      title = "NixOS Theme Switcher",
    })
  end

  return true
end

---@param step? integer 1 for next, -1 for previous
function M.cycle(step)
  step = step or 1
  local cur_idx = 0
  local cur_cs = M.state.colorscheme or vim.g.colors_name
  for i, entry in ipairs(M.themes) do
    if entry.colorscheme == cur_cs and entry.background == vim.o.background then
      cur_idx = i
      break
    end
  end
  local next_idx = ((cur_idx - 1 + step) % #M.themes) + 1
  local target = M.themes[next_idx]
  M.set_theme(target.id, { background = target.background, persist = true, notify = true })
end

function M.statusline_badge()
  local cs = M.state.colorscheme or vim.g.colors_name
  if M.state.mode == "omarchy" then
    return " " .. (cs or "nixos")
  end
  return " · " .. (cs or "theme")
end

-- ---------------------------------------------------------------------------
-- NvChad-Style Live-Preview Telescope Theme Picker
-- ---------------------------------------------------------------------------

function M.get_picker_entries()
  local omarchy_info = M.read_omarchy_colors()
  local entries = {}

  entries[#entries + 1] = {
    index = 1,
    id = "omarchy",
    mode = "omarchy",
    label = " NixOS System Theme Sync (Auto)",
    colorscheme = omarchy_info.colorscheme,
    background = omarchy_info.background,
    tag = "Auto · " .. omarchy_info.slug,
    icon = "",
    active = (M.state.mode == "omarchy"),
  }

  local active_cs = M.state.colorscheme or vim.g.colors_name
  for _, t in ipairs(M.themes) do
    local is_active = (M.state.mode == "manual")
      and (active_cs == t.colorscheme)
      and (vim.o.background == t.background)
    entries[#entries + 1] = {
      index = #entries + 1,
      id = t.id,
      mode = "manual",
      name = t.name,
      colorscheme = t.colorscheme,
      label = t.label,
      background = t.background,
      tag = t.background == "light" and "Light" or "Dark",
      icon = t.icon,
      family = t.family,
      active = is_active,
    }
  end

  return entries
end

---@param opts? table
function M.open(opts)
  opts = opts or {}

  local ok_tel, _ = pcall(require, "telescope")
  if not ok_tel then
    vim.notify("telescope.nvim is not available", vim.log.levels.ERROR, { title = "NixOS Theme Switcher" })
    return
  end

  local pickers = require("telescope.pickers")
  local finders = require("telescope.finders")
  local conf = require("telescope.config").values
  local actions = require("telescope.actions")
  local action_set = require("telescope.actions.set")
  local action_state = require("telescope.actions.state")
  local entry_display = require("telescope.pickers.entry_display")

  local entries = M.get_picker_entries()
  local default_idx = 1
  for i, item in ipairs(entries) do
    if item.active then
      default_idx = i
      break
    end
  end

  local snapshot = {
    mode = M.state.mode,
    theme = M.state.theme,
    colorscheme = M.state.colorscheme or vim.g.colors_name or "tokyonight-night",
    background = (vim.o.background == "light") and "light" or "dark",
  }

  M.sync_picker_highlights()

  local displayer = entry_display.create({
    separator = " ",
    items = {
      { width = 2 },
      { width = 32 },
      { remaining = true },
    },
  })

  local function make_display(entry)
    local item = entry.value
    local marker = item.active and { "●", "NvThemeActive" } or { " ", "NvThemeDarkTag" }
    local label_text = item.mode == "omarchy" and item.label or (item.icon .. "  " .. item.label)
    local label_hl = item.active and "NvThemeActive" or "NvThemeResultsNormal"
    local tag_hl = "NvThemeDarkTag"
    if item.mode == "omarchy" then
      tag_hl = "NvThemeAutoTag"
    elseif item.background == "light" then
      tag_hl = "NvThemeLightTag"
    end
    return displayer({
      marker,
      { label_text, label_hl },
      { "[" .. item.tag .. "]", tag_hl },
    })
  end

  local confirmed = false
  local closed = false
  local last_preview_key = snapshot.colorscheme .. "|" .. snapshot.background

  local function on_picker_closed()
    if closed then
      return
    end
    closed = true
    M.state.previewing = false
    if not confirmed then
      vim.schedule(function()
        M.state.mode = snapshot.mode
        M.state.theme = snapshot.theme
        M.apply_colorscheme(snapshot.colorscheme, snapshot.background)
      end)
    end
  end

  local function apply_window_highlights(picker)
    if not picker then
      return
    end
    local prompt_hl = table.concat({
      "Normal:NvThemePromptNormal",
      "NormalFloat:NvThemePromptNormal",
      "FloatBorder:NvThemePromptBorder",
      "FloatTitle:NvThemePromptTitle",
      "TelescopePromptNormal:NvThemePromptNormal",
      "TelescopePromptBorder:NvThemePromptBorder",
      "TelescopePromptTitle:NvThemePromptTitle",
      "TelescopePromptPrefix:NvThemePromptPrefix",
    }, ",")
    local results_hl = table.concat({
      "Normal:NvThemeResultsNormal",
      "NormalFloat:NvThemeResultsNormal",
      "FloatBorder:NvThemeResultsBorder",
      "FloatTitle:NvThemeResultsTitle",
      "TelescopeNormal:NvThemeResultsNormal",
      "TelescopeResultsNormal:NvThemeResultsNormal",
      "TelescopeResultsBorder:NvThemeResultsBorder",
      "TelescopeBorder:NvThemeResultsBorder",
      "TelescopeSelection:NvThemeSelection",
      "TelescopeSelectionCaret:NvThemeSelectionCaret",
      "TelescopeMatching:NvThemeMatching",
    }, ",")

    if picker.prompt_win and vim.api.nvim_win_is_valid(picker.prompt_win) then
      vim.wo[picker.prompt_win].winhighlight = prompt_hl
    end
    if picker.prompt_border and picker.prompt_border.winid and vim.api.nvim_win_is_valid(picker.prompt_border.winid) then
      vim.wo[picker.prompt_border.winid].winhighlight = prompt_hl
    end
    if picker.results_win and vim.api.nvim_win_is_valid(picker.results_win) then
      vim.wo[picker.results_win].winhighlight = results_hl
    end
    if picker.results_border and picker.results_border.winid and vim.api.nvim_win_is_valid(picker.results_border.winid) then
      vim.wo[picker.results_border.winid].winhighlight = results_hl
    end
  end

  local function preview_current_selection(prompt_bufnr)
    if confirmed or closed or not vim.api.nvim_buf_is_valid(prompt_bufnr) then
      return
    end
    local sel = action_state.get_selected_entry()
    if not sel or not sel.value then
      return
    end
    local item = sel.value
    local cs, bg
    if item.mode == "omarchy" then
      local om = M.read_omarchy_colors()
      cs, bg = om.colorscheme, om.background
    else
      cs, bg = item.colorscheme, item.background
    end

    local key = cs .. "|" .. bg
    if key == last_preview_key then
      return
    end
    last_preview_key = key

    M.apply_colorscheme(cs, bg)
    local picker = action_state.get_current_picker(prompt_bufnr)
    apply_window_highlights(picker)
    pcall(vim.cmd.redraw)
  end

  M.state.previewing = true

  local picker = pickers.new(opts, {
    prompt_title = "   NixOS Theme Switcher ",
    results_title = false,
    previewer = false,
    prompt_prefix = "   ",
    selection_caret = "  ",
    entry_prefix = "   ",
    initial_mode = "insert",
    sorting_strategy = "ascending",
    layout_strategy = "vertical",
    layout_config = {
      width = 58,
      height = 20,
      prompt_position = "top",
      mirror = true,
    },
    border = true,
    borderchars = {
      prompt = { "▀", "▐", "▄", "▌", "▛", "▜", "▟", "▙" },
      results = { "▀", "▐", "▄", "▌", "▛", "▜", "▟", "▙" },
    },
    default_selection_index = default_idx,
    finder = finders.new_table({
      results = entries,
      entry_maker = function(item)
        local ordinal = table.concat({
          item.label or "",
          item.colorscheme or "",
          item.tag or "",
          item.family or "",
        }, " ")
        return {
          value = item,
          display = make_display,
          ordinal = ordinal,
        }
      end,
    }),
    sorter = conf.generic_sorter(opts),
    on_complete = {
      function(self)
        apply_window_highlights(self)
        if self.prompt_bufnr then
          vim.schedule(function()
            preview_current_selection(self.prompt_bufnr)
          end)
        end
      end,
    },
    attach_mappings = function(prompt_bufnr, map)
      vim.api.nvim_create_autocmd({ "BufDelete", "BufUnload", "BufWipeout" }, {
        buffer = prompt_bufnr,
        once = true,
        callback = on_picker_closed,
      })

      local function cancel_picker()
        actions.close(prompt_bufnr)
        on_picker_closed()
      end

      action_set.shift_selection:enhance({
        post = function()
          preview_current_selection(prompt_bufnr)
        end,
      })

      actions.select_default:replace(function()
        local sel = action_state.get_selected_entry()
        confirmed = true
        closed = true
        M.state.previewing = false
        actions.close(prompt_bufnr)
        if not sel or not sel.value then
          return
        end
        local item = sel.value
        if item.mode == "omarchy" then
          M.enable_omarchy_sync({ notify = true })
        else
          M.set_theme(item.id, {
            background = item.background,
            persist = true,
            notify = true,
          })
        end
      end)

      map("i", "<Esc>", cancel_picker)
      map("i", "<C-c>", cancel_picker)
      map("i", "<C-j>", actions.move_selection_next)
      map("i", "<C-k>", actions.move_selection_previous)
      map("n", "<Esc>", cancel_picker)
      map("n", "q", cancel_picker)

      return true
    end,
  })

  local orig_close_windows = picker.close_windows
  picker.close_windows = function(...)
    local res = orig_close_windows(...)
    on_picker_closed()
    return res
  end

  picker:find()
  apply_window_highlights(picker)
end

return M
