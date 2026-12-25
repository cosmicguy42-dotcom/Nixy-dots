-- ============================================================================
-- Dynamic Matugen Colorscheme for Neovim (LazyVim + Treesitter + LSP + Snacks)
-- Reads newest palette from ~/.config/quickshell/colors.json,
-- ~/.cache/theme/colors.json, or ~/.config/omarchy/current/colors.json.
-- Supports both minimal 7-key matugen JSON (`bg`, `surface`, `fg`, `muted`,
-- `accent`, `accent_alt`, `urgent`) and full 24-key extended palettes.
-- ============================================================================

vim.cmd("hi clear")
if vim.fn.exists("syntax_on") == 1 then
  vim.cmd("syntax reset")
end
vim.g.colors_name = "matugen"

local uv = vim.uv or vim.loop
local home = (uv.os_homedir and uv.os_homedir()) or vim.env.HOME or vim.fn.expand("~")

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

local function read_raw_palette()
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
      local f = io.open(p, "r")
      if f then
        local raw = f:read("*a")
        f:close()
        local ok, data = pcall(vim.json.decode, raw or "")
        if ok and type(data) == "table" and is_hex(data.bg) and is_hex(data.fg) then
          local mt = mtime_ns(st)
          if mt > best_mtime then
            best_mtime = mt
            best_data = data
          end
        end
      end
    end
  end

  return best_data
end

local function normalize_palette(raw)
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

local c = normalize_palette(read_raw_palette())
vim.o.background = c.variant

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
