-- ============================================================================
-- Official Upstream Omarchy 24-Key Palette Engine & Built-in Fallbacks
-- Supports dynamic `matugen` palettes, `~/.config/themes/<slug>/colors.json`,
-- and all 13 palette-driven official Omarchy themes standalone.
-- ============================================================================

local M = {}

local uv = vim.uv or vim.loop
local home = (uv.os_homedir and uv.os_homedir()) or vim.env.HOME or vim.fn.expand("~")

---Exact 24-key upstream palettes for the 13 palette-driven official Omarchy themes
M.builtin = {
  ["afterglow"] = {
    name = "afterglow",
    display_name = "Afterglow",
    variant = "dark",
    bg = "#05182e",
    bg_alt = "#031222",
    surface = "#0a2540",
    surface_alt = "#134e5a",
    overlay = "#134e5a",
    fg = "#f6dcac",
    fg_dim = "#a7c9c6",
    muted = "#2a6b78",
    border = "#134e5a",
    accent = "#faa968",
    accent_alt = "#8cbfb8",
    red = "#f85525",
    green = "#028391",
    yellow = "#e97b3c",
    blue = "#3f8f8a",
    magenta = "#3f8f8a",
    cyan = "#8cbfb8",
    orange = "#faa968",
    urgent = "#f85525",
  },
  ["anduril-bluechip"] = {
    name = "anduril-bluechip",
    display_name = "Anduril Bluechip",
    variant = "dark",
    bg = "#0a0b0c",
    bg_alt = "#060707",
    surface = "#1a1c1e",
    surface_alt = "#12254d",
    overlay = "#253863",
    fg = "#d6d4cd",
    fg_dim = "#e4e2dc",
    muted = "#4d4f52",
    border = "#282c30",
    accent = "#3d7bff",
    accent_alt = "#3fa9d6",
    red = "#d8414f",
    green = "#8fa67a",
    yellow = "#ba9f80",
    blue = "#3d7bff",
    magenta = "#8f8fc4",
    cyan = "#3fa9d6",
    orange = "#d08a55",
    urgent = "#f05d6b",
  },
  ["ethereal"] = {
    name = "ethereal",
    display_name = "Ethereal",
    variant = "dark",
    bg = "#060b1e",
    bg_alt = "#040816",
    surface = "#131a3a",
    surface_alt = "#252e56",
    overlay = "#252e56",
    fg = "#ffcead",
    fg_dim = "#c9b8a6",
    muted = "#6d7db6",
    border = "#252e56",
    accent = "#7d82d9",
    accent_alt = "#c89dc1",
    red = "#ed5b5a",
    green = "#92a593",
    yellow = "#e9bb4f",
    blue = "#7d82d9",
    magenta = "#c89dc1",
    cyan = "#a3bfd1",
    orange = "#eb8b54",
    urgent = "#ed5b5a",
  },
  ["hackerman"] = {
    name = "hackerman",
    display_name = "Hackerman",
    variant = "dark",
    bg = "#0b0c16",
    bg_alt = "#080910",
    surface = "#151828",
    surface_alt = "#1f253a",
    overlay = "#2d3450",
    fg = "#ddf7ff",
    fg_dim = "#b5c5db",
    muted = "#6a6e95",
    border = "#1f253a",
    accent = "#82fb9c",
    accent_alt = "#7cf8f7",
    red = "#50f872",
    green = "#4fe88f",
    yellow = "#50f7d4",
    blue = "#829dd4",
    magenta = "#86a7df",
    cyan = "#7cf8f7",
    orange = "#50f7a3",
    urgent = "#50f872",
  },
  ["jade-horse"] = {
    name = "jade-horse",
    display_name = "Jade Horse",
    variant = "dark",
    bg = "#142620",
    bg_alt = "#0f1e19",
    surface = "#203b31",
    surface_alt = "#2b5147",
    overlay = "#2b5147",
    fg = "#dfede5",
    fg_dim = "#bed6c9",
    muted = "#64887b",
    border = "#2b5147",
    accent = "#8bcbb1",
    accent_alt = "#86c7c5",
    red = "#d88d91",
    green = "#8bcbb1",
    yellow = "#c5cc91",
    blue = "#96b7d0",
    magenta = "#b7a1c8",
    cyan = "#86c7c5",
    orange = "#d2ab8d",
    urgent = "#d88d91",
  },
  ["last-horizon"] = {
    name = "last-horizon",
    display_name = "Last Horizon",
    variant = "dark",
    bg = "#0c0b0c",
    bg_alt = "#090809",
    surface = "#181618",
    surface_alt = "#282325",
    overlay = "#584e51",
    fg = "#fafcfb",
    fg_dim = "#cfd3cd",
    muted = "#584e51",
    border = "#584e51",
    accent = "#b59790",
    accent_alt = "#a5a0b6",
    red = "#c38b7b",
    green = "#87a9b0",
    yellow = "#6b5e73",
    blue = "#b59790",
    magenta = "#c4d8e2",
    cyan = "#a5a0b6",
    orange = "#c38b7b",
    urgent = "#c38b7b",
  },
  ["lumon"] = {
    name = "lumon",
    display_name = "Lumon",
    variant = "dark",
    bg = "#16242d",
    bg_alt = "#101b21",
    surface = "#1b2d40",
    surface_alt = "#243d56",
    overlay = "#304860",
    fg = "#d6e2ee",
    fg_dim = "#9dcae5",
    muted = "#4d86b0",
    border = "#243d56",
    accent = "#8bc9eb",
    accent_alt = "#b4e4f6",
    red = "#4d86b0",
    green = "#5e95bc",
    yellow = "#6fa4c9",
    blue = "#6fb8e3",
    magenta = "#8bc9eb",
    cyan = "#b4e4f6",
    orange = "#8bc9eb",
    urgent = "#73a6cb",
  },
  ["lupine"] = {
    name = "lupine",
    display_name = "Lupine",
    variant = "light",
    bg = "#fafafa",
    bg_alt = "#ececec",
    surface = "#f0f0f0",
    surface_alt = "#e0e0e0",
    overlay = "#d0d0d0",
    fg = "#212121",
    fg_dim = "#424242",
    muted = "#757575",
    border = "#d0d0d0",
    accent = "#3264eb",
    accent_alt = "#8a4ad7",
    red = "#c900c4",
    green = "#4a2fd0",
    yellow = "#026fde",
    blue = "#3264eb",
    magenta = "#8a4ad7",
    cyan = "#0c67de",
    orange = "#026fde",
    urgent = "#c900c4",
  },
  ["miasma"] = {
    name = "miasma",
    display_name = "Miasma",
    variant = "dark",
    bg = "#222222",
    bg_alt = "#191919",
    surface = "#2c2c2c",
    surface_alt = "#383838",
    overlay = "#484848",
    fg = "#c2c2b0",
    fg_dim = "#8a8a7e",
    muted = "#666666",
    border = "#383838",
    accent = "#78824b",
    accent_alt = "#c9a554",
    red = "#685742",
    green = "#5f875f",
    yellow = "#b36d43",
    blue = "#78824b",
    magenta = "#bb7744",
    cyan = "#c9a554",
    orange = "#8d6242",
    urgent = "#b36d43",
  },
  ["solitude"] = {
    name = "solitude",
    display_name = "Solitude",
    variant = "dark",
    bg = "#101315",
    bg_alt = "#0c0e10",
    surface = "#181c1f",
    surface_alt = "#242a2e",
    overlay = "#343d41",
    fg = "#cacccc",
    fg_dim = "#a5aeb4",
    muted = "#4b4e55",
    border = "#242a2e",
    accent = "#798186",
    accent_alt = "#9fa5a9",
    red = "#de6145",
    green = "#9fa5a9",
    yellow = "#d9dbdc",
    blue = "#798186",
    magenta = "#aeaeae",
    cyan = "#707070",
    orange = "#c9c2b4",
    urgent = "#de6145",
  },
  ["starship"] = {
    name = "starship",
    display_name = "Starship",
    variant = "dark",
    bg = "#1c1c1e",
    bg_alt = "#161618",
    surface = "#2c2c2e",
    surface_alt = "#3a3a3c",
    overlay = "#48484a",
    fg = "#f5f5f7",
    fg_dim = "#d1d1d6",
    muted = "#8e8e93",
    border = "#3a3a3c",
    accent = "#ff9f0a",
    accent_alt = "#a6dcef",
    red = "#ff5f4a",
    green = "#ff9f0a",
    yellow = "#ffc27a",
    blue = "#8fb8de",
    magenta = "#ff8fa3",
    cyan = "#a6dcef",
    orange = "#ff6a3d",
    urgent = "#ff5f4a",
  },
  ["vantablack"] = {
    name = "vantablack",
    display_name = "Vantablack",
    variant = "dark",
    bg = "#000000",
    bg_alt = "#090909",
    surface = "#121212",
    surface_alt = "#1a1a1a",
    overlay = "#262626",
    fg = "#ffffff",
    fg_dim = "#ececec",
    muted = "#7a7a7a",
    border = "#1a1a1a",
    accent = "#8d8d8d",
    accent_alt = "#b0b0b0",
    red = "#a4a4a4",
    green = "#b6b6b6",
    yellow = "#cecece",
    blue = "#8d8d8d",
    magenta = "#9b9b9b",
    cyan = "#b0b0b0",
    orange = "#b9b9b9",
    urgent = "#cecece",
  },
  ["white"] = {
    name = "white",
    display_name = "White",
    variant = "light",
    bg = "#ffffff",
    bg_alt = "#f5f5f5",
    surface = "#ebebeb",
    surface_alt = "#dcdcdc",
    overlay = "#c0c0c0",
    fg = "#000000",
    fg_dim = "#2a2a2a",
    muted = "#808080",
    border = "#d0d0d0",
    accent = "#6e6e6e",
    accent_alt = "#3e3e3e",
    red = "#2a2a2a",
    green = "#3a3a3a",
    yellow = "#4a4a4a",
    blue = "#1a1a1a",
    magenta = "#2e2e2e",
    cyan = "#3e3e3e",
    orange = "#4a4a4a",
    urgent = "#2a2a2a",
  },
}

local function hex_to_rgb(hex)
  hex = tostring(hex or "#000000"):gsub("#", "")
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

local function mtime_ns(stat)
  if not stat or not stat.mtime then
    return 0
  end
  return (stat.mtime.sec or 0) * 1e9 + (stat.mtime.nsec or 0)
end

local function read_json_file(path)
  if not path or not uv.fs_stat(path) then
    return nil
  end
  local f = io.open(path, "r")
  if not f then
    return nil
  end
  local raw = f:read("*a")
  f:close()
  local ok, data = pcall(vim.json.decode, raw or "")
  if ok and type(data) == "table" and is_hex(data.bg) and is_hex(data.fg) then
    return data
  end
  return nil
end

function M.normalize_palette(raw)
  raw = raw or {}
  local bg = is_hex(raw.bg) and raw.bg or "#1a1b26"
  local r, g, b = hex_to_rgb(bg)
  local lum = 0.299 * r + 0.587 * g + 0.114 * b
  local variant = (raw.variant == "light" or raw.variant == "dark") and raw.variant or (lum > 140 and "light" or "dark")
  local is_light = variant == "light"

  local fg = is_hex(raw.fg) and raw.fg or (is_light and "#1e1e2e" or "#c0caf5")
  local surface = is_hex(raw.surface) and raw.surface or shift_hex(bg, is_light and -12 or 12)
  local muted = is_hex(raw.muted) and raw.muted or blend_hex(fg, bg, 0.48)
  local accent = is_hex(raw.accent) and raw.accent or "#7aa2f7"
  local accent_alt = is_hex(raw.accent_alt) and raw.accent_alt or blend_hex(accent, "#cba6f7", 0.5)
  local urgent = is_hex(raw.urgent) and raw.urgent or (is_hex(raw.red) and raw.red or "#f7768e")

  local bg_alt = is_hex(raw.bg_alt) and raw.bg_alt or shift_hex(bg, is_light and -6 or -5)
  local surface_alt = is_hex(raw.surface_alt) and raw.surface_alt or blend_hex(fg, surface, 0.10)
  local overlay = is_hex(raw.overlay) and raw.overlay or blend_hex(accent, bg, is_light and 0.20 or 0.26)
  local fg_dim = is_hex(raw.fg_dim) and raw.fg_dim or blend_hex(fg, muted, 0.72)
  local border = is_hex(raw.border) and raw.border or blend_hex(accent, surface, 0.38)

  local red = is_hex(raw.red) and raw.red or urgent
  local green = is_hex(raw.green) and raw.green or blend_hex(accent, is_light and "#40a02b" or "#9ece6a", 0.35)
  local yellow = is_hex(raw.yellow) and raw.yellow or blend_hex(accent_alt, is_light and "#df8e1d" or "#e0af68", 0.35)
  local blue = is_hex(raw.blue) and raw.blue or accent
  local magenta = is_hex(raw.magenta) and raw.magenta or accent_alt
  local cyan = is_hex(raw.cyan) and raw.cyan or blend_hex(accent, green, 0.50)
  local orange = is_hex(raw.orange) and raw.orange or blend_hex(urgent, yellow, 0.55)

  return {
    variant = variant,
    bg = bg,
    bg_alt = bg_alt,
    surface = surface,
    surface_alt = surface_alt,
    overlay = overlay,
    fg = fg,
    fg_dim = fg_dim,
    muted = muted,
    border = border,
    accent = accent,
    accent_alt = accent_alt,
    red = red,
    green = green,
    yellow = yellow,
    blue = blue,
    magenta = magenta,
    cyan = cyan,
    orange = orange,
    urgent = urgent,
  }
end

function M.read_active_colors_json()
  local explicit = vim.g.matugen_colors_path or vim.env.OMARCHY_COLORS_JSON
  local candidates = explicit and { explicit }
    or {
      home .. "/.config/quickshell/colors.json",
      home .. "/.cache/theme/colors.json",
      home .. "/.config/omarchy/current/colors.json",
    }

  local best_data = nil
  local best_mtime = -1

  for _, p in ipairs(candidates) do
    local st = uv.fs_stat(p)
    if st then
      local data = read_json_file(p)
      if data then
        local mt = mtime_ns(st)
        if mt > best_mtime then
          best_mtime = mt
          best_data = data
        end
      end
    end
  end

  return best_data
end

function M.load_slug_palette(slug)
  -- 1. If active colors.json already carries this exact slug's hex palette, use it
  local active = M.read_active_colors_json()
  if active and active.name == slug then
    return active
  end

  -- 2. Check `~/.config/themes/<slug>/colors.json` and `~/.config/omarchy/themes/<slug>/colors.json`
  local disk_paths = {
    home .. "/.config/themes/" .. slug .. "/colors.json",
    home .. "/.config/omarchy/themes/" .. slug .. "/colors.json",
  }
  for _, p in ipairs(disk_paths) do
    local data = read_json_file(p)
    if data then
      return data
    end
  end

  -- 3. Built-in exact 24-key upstream Omarchy fallback
  return M.builtin[slug]
end

function M.render_highlights(raw_palette, colors_name)
  vim.cmd("hi clear")
  if vim.fn.exists("syntax_on") == 1 then
    vim.cmd("syntax reset")
  end

  local c = M.normalize_palette(raw_palette)
  vim.o.background = c.variant
  vim.g.colors_name = colors_name or "matugen"

  local hl = function(group, opts)
    vim.api.nvim_set_hl(0, group, opts)
  end

  -- Core Editor UI
  hl("Normal", { fg = c.fg, bg = c.bg })
  hl("NormalNC", { fg = c.fg_dim, bg = c.bg })
  hl("NormalFloat", { fg = c.fg, bg = c.surface })
  hl("FloatBorder", { fg = c.border, bg = c.surface })
  hl("FloatTitle", { fg = c.bg, bg = c.accent, bold = true })
  hl("Cursor", { fg = c.bg, bg = c.accent })
  hl("CursorLine", { bg = c.surface })
  hl("CursorColumn", { bg = c.surface })
  hl("CursorLineNr", { fg = c.accent, bold = true })
  hl("LineNr", { fg = c.muted })
  hl("LineNrAbove", { fg = c.muted })
  hl("LineNrBelow", { fg = c.muted })
  hl("SignColumn", { fg = c.muted, bg = c.bg })
  hl("EndOfBuffer", { fg = c.bg, bg = c.bg })
  hl("ColorColumn", { bg = c.surface })
  hl("Visual", { bg = c.overlay })
  hl("Search", { fg = c.bg, bg = c.yellow, bold = true })
  hl("IncSearch", { fg = c.bg, bg = c.orange, bold = true })
  hl("CurSearch", { fg = c.bg, bg = c.accent, bold = true })
  hl("MatchParen", { fg = c.accent, bg = c.surface_alt, bold = true })
  hl("VertSplit", { fg = c.border })
  hl("WinSeparator", { fg = c.border })
  hl("StatusLine", { fg = c.fg, bg = c.surface })
  hl("StatusLineNC", { fg = c.muted, bg = c.bg_alt })
  hl("TabLine", { fg = c.muted, bg = c.bg_alt })
  hl("TabLineFill", { bg = c.bg_alt })
  hl("TabLineSel", { fg = c.fg, bg = c.bg, bold = true })
  hl("WinBar", { fg = c.fg_dim, bg = c.bg })
  hl("WinBarNC", { fg = c.muted, bg = c.bg })
  hl("Pmenu", { fg = c.fg, bg = c.surface })
  hl("PmenuSel", { fg = c.bg, bg = c.accent, bold = true })
  hl("PmenuSbar", { bg = c.surface_alt })
  hl("PmenuThumb", { bg = c.muted })
  hl("Folded", { fg = c.fg_dim, bg = c.surface })
  hl("FoldColumn", { fg = c.muted, bg = c.bg })
  hl("NonText", { fg = c.border })
  hl("Whitespace", { fg = c.border })
  hl("SpecialKey", { fg = c.muted })
  hl("Directory", { fg = c.accent, bold = true })
  hl("Title", { fg = c.accent, bold = true })
  hl("ErrorMsg", { fg = c.urgent, bold = true })
  hl("WarningMsg", { fg = c.yellow, bold = true })
  hl("MoreMsg", { fg = c.green })
  hl("Question", { fg = c.cyan })
  hl("Conceal", { fg = c.muted })

  -- Standard Syntax & Treesitter
  hl("Comment", { fg = c.muted, italic = true })
  hl("Constant", { fg = c.orange })
  hl("String", { fg = c.green })
  hl("Character", { fg = c.green })
  hl("Number", { fg = c.orange })
  hl("Boolean", { fg = c.orange, bold = true })
  hl("Float", { fg = c.orange })
  hl("Identifier", { fg = c.fg })
  hl("Function", { fg = c.blue })
  hl("Statement", { fg = c.magenta })
  hl("Conditional", { fg = c.magenta })
  hl("Repeat", { fg = c.magenta })
  hl("Label", { fg = c.accent_alt })
  hl("Operator", { fg = c.cyan })
  hl("Keyword", { fg = c.magenta, italic = true })
  hl("Exception", { fg = c.red })
  hl("PreProc", { fg = c.cyan })
  hl("Include", { fg = c.magenta })
  hl("Define", { fg = c.magenta })
  hl("Macro", { fg = c.cyan })
  hl("Type", { fg = c.yellow })
  hl("StorageClass", { fg = c.magenta })
  hl("Structure", { fg = c.yellow })
  hl("Typedef", { fg = c.yellow })
  hl("Special", { fg = c.cyan })
  hl("Delimiter", { fg = c.fg_dim })
  hl("Underlined", { underline = true })
  hl("Todo", { fg = c.bg, bg = c.yellow, bold = true })
  hl("Error", { fg = c.urgent })

  hl("@variable", { fg = c.fg })
  hl("@variable.builtin", { fg = c.red, italic = true })
  hl("@variable.parameter", { fg = c.fg_dim })
  hl("@variable.member", { fg = c.cyan })
  hl("@property", { fg = c.cyan })
  hl("@constant", { link = "Constant" })
  hl("@constant.builtin", { fg = c.orange, bold = true })
  hl("@module", { fg = c.yellow })
  hl("@string", { link = "String" })
  hl("@string.escape", { fg = c.magenta })
  hl("@function", { link = "Function" })
  hl("@function.builtin", { fg = c.cyan })
  hl("@function.method", { fg = c.blue })
  hl("@constructor", { fg = c.yellow })
  hl("@keyword", { link = "Keyword" })
  hl("@keyword.return", { fg = c.red, italic = true })
  hl("@keyword.function", { fg = c.magenta })
  hl("@type", { link = "Type" })
  hl("@type.builtin", { fg = c.yellow, italic = true })
  hl("@operator", { link = "Operator" })
  hl("@punctuation.delimiter", { fg = c.fg_dim })
  hl("@punctuation.bracket", { fg = c.fg_dim })
  hl("@tag", { fg = c.accent })
  hl("@tag.attribute", { fg = c.yellow })
  hl("@tag.delimiter", { fg = c.muted })

  -- Diagnostics, Diff & GitSigns
  hl("DiagnosticError", { fg = c.urgent })
  hl("DiagnosticWarn", { fg = c.yellow })
  hl("DiagnosticInfo", { fg = c.cyan })
  hl("DiagnosticHint", { fg = c.accent_alt })
  hl("DiagnosticOk", { fg = c.green })
  hl("DiagnosticUnderlineError", { undercurl = true, sp = c.urgent })
  hl("DiagnosticUnderlineWarn", { undercurl = true, sp = c.yellow })
  hl("DiagnosticUnderlineInfo", { undercurl = true, sp = c.cyan })
  hl("DiagnosticUnderlineHint", { undercurl = true, sp = c.accent_alt })

  hl("DiffAdd", { bg = c.surface })
  hl("DiffChange", { bg = c.surface_alt })
  hl("DiffDelete", { fg = c.red, bg = c.bg_alt })
  hl("DiffText", { bg = c.overlay })
  hl("GitSignsAdd", { fg = c.green })
  hl("GitSignsChange", { fg = c.yellow })
  hl("GitSignsDelete", { fg = c.red })

  -- Snacks Dashboard, Neo-tree, Telescope, WhichKey, Noice, BlinkCmp
  hl("SnacksDashboardHeader", { fg = c.accent, bold = true })
  hl("SnacksDashboardIcon", { fg = c.accent })
  hl("SnacksDashboardKey", { fg = c.accent_alt, bold = true })
  hl("SnacksDashboardDesc", { fg = c.fg_dim })
  hl("SnacksDashboardFooter", { fg = c.muted, italic = true })
  hl("SnacksDashboardSpecial", { fg = c.accent, bold = true })

  hl("NeoTreeNormal", { fg = c.fg_dim, bg = c.bg_alt })
  hl("NeoTreeNormalNC", { fg = c.fg_dim, bg = c.bg_alt })
  hl("NeoTreeWinSeparator", { fg = c.border, bg = c.bg_alt })
  hl("NeoTreeDirectoryName", { fg = c.accent })
  hl("NeoTreeDirectoryIcon", { fg = c.accent })
  hl("NeoTreeRootName", { fg = c.accent, bold = true })
  hl("NeoTreeGitModified", { fg = c.yellow })
  hl("NeoTreeGitAdded", { fg = c.green })
  hl("NeoTreeGitDeleted", { fg = c.red })

  hl("TelescopeNormal", { fg = c.fg, bg = c.bg_alt })
  hl("TelescopeBorder", { fg = c.border, bg = c.bg_alt })
  hl("TelescopePromptNormal", { fg = c.fg, bg = c.surface })
  hl("TelescopePromptBorder", { fg = c.surface, bg = c.surface })
  hl("TelescopePromptTitle", { fg = c.bg, bg = c.accent, bold = true })
  hl("TelescopeSelection", { fg = c.fg, bg = c.surface_alt, bold = true })
  hl("TelescopeMatching", { fg = c.accent, bold = true })

  hl("WhichKey", { fg = c.accent, bold = true })
  hl("WhichKeyGroup", { fg = c.magenta })
  hl("WhichKeyDesc", { fg = c.fg_dim })
  hl("NoiceCmdlinePopupBorder", { fg = c.accent })
  hl("NoiceCmdlineIcon", { fg = c.accent })
  hl("BlinkCmpMenu", { fg = c.fg, bg = c.surface })
  hl("BlinkCmpMenuBorder", { fg = c.border, bg = c.surface })
  hl("BlinkCmpMenuSelection", { fg = c.bg, bg = c.accent, bold = true })
  hl("BufferLineFill", { bg = c.bg_alt })

  -- Embedded Terminal ANSI Palette
  vim.g.terminal_color_0 = c.surface
  vim.g.terminal_color_1 = c.red
  vim.g.terminal_color_2 = c.green
  vim.g.terminal_color_3 = c.yellow
  vim.g.terminal_color_4 = c.blue
  vim.g.terminal_color_5 = c.magenta
  vim.g.terminal_color_6 = c.cyan
  vim.g.terminal_color_7 = c.fg_dim
  vim.g.terminal_color_8 = c.muted
  vim.g.terminal_color_9 = c.red
  vim.g.terminal_color_10 = c.green
  vim.g.terminal_color_11 = c.yellow
  vim.g.terminal_color_12 = c.blue
  vim.g.terminal_color_13 = c.magenta
  vim.g.terminal_color_14 = c.cyan
  vim.g.terminal_color_15 = c.fg
end

function M.apply_slug(slug)
  local palette = M.load_slug_palette(slug)
  M.render_highlights(palette, slug)
end

function M.apply_active_matugen()
  local palette = M.read_active_colors_json()
  M.render_highlights(palette, "matugen")
end

return M
