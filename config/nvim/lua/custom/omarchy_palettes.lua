-- Single-source Omarchy & Matugen 24-key palette engine (~145 LOC)
-- Reads `~/.config/omarchy/palettes.json` via `vim.json.decode` + active `colors.json`.
local M, uv = {}, vim.uv or vim.loop
local home = (uv.os_homedir and uv.os_homedir()) or vim.env.HOME or vim.fn.expand("~")
local SLUGS = { afterglow = "dark", ["anduril-bluechip"] = "dark", ["blueberry-dark"] = "dark", ["chaos-theory"] = "dark", ethereal = "dark", hackerman = "dark", ["jade-horse"] = "dark", ["last-horizon"] = "dark", lumon = "dark", lupine = "light", miasma = "dark", solitude = "dark", starship = "dark", vantablack = "dark", white = "light" }

function M.hex_to_rgb(h)
  h = tostring(h or "#000000"):gsub("#", ""); if #h ~= 6 then return 26, 27, 38 end
  return tonumber(h:sub(1, 2), 16) or 0, tonumber(h:sub(3, 4), 16) or 0, tonumber(h:sub(5, 6), 16) or 0
end
function M.rgb_to_hex(r, g, b)
  local function cl(v) return math.max(0, math.min(255, math.floor(v + 0.5))) end
  return string.format("#%02x%02x%02x", cl(r), cl(g), cl(b))
end
function M.shift_hex(h, d) local r, g, b = M.hex_to_rgb(h); return M.rgb_to_hex(r + d, g + d, b + d) end
function M.blend_hex(f, b, a)
  local r1, g1, b1 = M.hex_to_rgb(f); local r2, g2, b2 = M.hex_to_rgb(b)
  return M.rgb_to_hex(r1 * a + r2 * (1 - a), g1 * a + g2 * (1 - a), b1 * a + b2 * (1 - a))
end
function M.luminance(h) local r, g, b = M.hex_to_rgb(h); return 0.299 * r + 0.587 * g + 0.114 * b end
function M.rgb_distance(a, b) local r1, g1, b1 = M.hex_to_rgb(a); local r2, g2, b2 = M.hex_to_rgb(b); return math.sqrt((r1 - r2) ^ 2 + (g1 - g2) ^ 2 + (b1 - b2) ^ 2) end
function M.lum_distance(a, b) return math.abs(M.luminance(a) - M.luminance(b)) end

local function is_hex(s) return type(s) == "string" and s:match("^#%x%x%x%x%x%x$") ~= nil end
local function fg_on(h) return M.luminance(h) > 138 and "#11131a" or "#f5f7ff" end
local function mtime_ns(st) return st and st.mtime and ((st.mtime.sec or 0) * 1e9 + (st.mtime.nsec or 0)) or 0 end
local function read_json(p)
  local st = p and uv.fs_stat(p); if not st then return nil, 0 end
  local f = io.open(p, "r"); if not f then return nil, 0 end
  local raw = f:read("*a"); f:close()
  local ok, d = pcall(vim.json.decode, raw or ""); if ok and type(d) == "table" then return d, mtime_ns(st) end
  return nil, 0
end

local pcache = { mt = -1, data = nil }
local function read_palettes()
  local p = home .. "/.config/omarchy/palettes.json"
  local st = uv.fs_stat(p); if not st then return nil end
  local mt = mtime_ns(st)
  if pcache.mt ~= mt or not pcache.data then local d = read_json(p); if d then pcache = { mt = mt, data = d } end end
  return pcache.data
end

M.builtin = setmetatable({}, {
  __index = function(_, k)
    if not SLUGS[k] then return nil end
    local cat = read_palettes(); if cat and type(cat[k]) == "table" then return cat[k] end
    local l = SLUGS[k] == "light"
    return { name = k, variant = SLUGS[k], bg = l and "#fafafa" or "#11131a", fg = l and "#1e1e2e" or "#e4e6f0", accent = "#7aa2f7" }
  end,
})

function M.compute_visual_bg(bg, cl_bg, accent, is_light)
  local target, cand = M.blend_hex(accent, is_light and "#000000" or "#ffffff", 0.60), M.blend_hex(accent, bg, is_light and 0.32 or 0.38)
  for _ = 1, 16 do
    local d_cl_rgb, d_cl_lum = cl_bg and M.rgb_distance(cand, cl_bg) or 999, cl_bg and M.lum_distance(cand, cl_bg) or 999
    if M.rgb_distance(cand, bg) >= 68 and M.lum_distance(cand, bg) >= 42 and d_cl_rgb >= 42 and d_cl_lum >= 26 then break end
    cand = M.blend_hex(target, cand, 0.22)
  end
  return cand
end

function M.normalize_palette(raw)
  raw = raw or {}
  local bg = is_hex(raw.bg) and raw.bg or "#1a1b26"
  local variant = (raw.variant == "light" or raw.variant == "dark") and raw.variant or (M.luminance(bg) > 140 and "light" or "dark")
  local l = variant == "light"
  local fg, surface = is_hex(raw.fg) and raw.fg or (l and "#1e1e2e" or "#c0caf5"), is_hex(raw.surface) and raw.surface or M.shift_hex(bg, l and -12 or 14)
  local muted, accent = is_hex(raw.muted) and raw.muted or M.blend_hex(fg, bg, 0.48), is_hex(raw.accent) and raw.accent or "#7aa2f7"
  local accent_alt, urgent = is_hex(raw.accent_alt) and raw.accent_alt or M.blend_hex(accent, "#cba6f7", 0.5), is_hex(raw.urgent) and raw.urgent or (is_hex(raw.red) and raw.red or "#f7768e")
  local surface_alt, cursorline = is_hex(raw.surface_alt) and raw.surface_alt or M.blend_hex(fg, surface, 0.12), M.blend_hex(fg, bg, l and 0.06 or 0.08)
  local visual, select_row = M.compute_visual_bg(bg, cursorline, accent, l), M.blend_hex(accent, surface, l and 0.24 or 0.28)
  if M.rgb_distance(select_row, surface) < 34 then select_row = M.shift_hex(surface, l and -24 or 24) end
  local lsp_ref = M.blend_hex(accent, bg, l and 0.18 or 0.22); if M.rgb_distance(lsp_ref, bg) < 34 then lsp_ref = M.shift_hex(bg, l and -22 or 22) end
  local green, yellow = is_hex(raw.green) and raw.green or M.blend_hex(accent, l and "#40a02b" or "#9ece6a", 0.35), is_hex(raw.yellow) and raw.yellow or M.blend_hex(accent_alt, l and "#df8e1d" or "#e0af68", 0.35)
  return {
    variant = variant, bg = bg, bg_alt = is_hex(raw.bg_alt) and raw.bg_alt or M.shift_hex(bg, -6), surface = surface, surface_alt = surface_alt,
    overlay = (is_hex(raw.overlay) and M.rgb_distance(raw.overlay, bg) >= 42) and raw.overlay or M.blend_hex(fg, surface_alt, 0.18),
    cursorline = cursorline, visual = visual, select_row = select_row, lsp_ref = lsp_ref, fg = fg,
    fg_dim = is_hex(raw.fg_dim) and raw.fg_dim or M.blend_hex(fg, muted, 0.72), muted = muted,
    border = (is_hex(raw.border) and M.rgb_distance(raw.border, bg) >= 24) and raw.border or M.blend_hex(accent, surface, 0.38),
    accent = accent, accent_alt = accent_alt, red = is_hex(raw.red) and raw.red or urgent, green = green, yellow = yellow,
    blue = is_hex(raw.blue) and raw.blue or accent, magenta = is_hex(raw.magenta) and raw.magenta or accent_alt,
    cyan = is_hex(raw.cyan) and raw.cyan or M.blend_hex(accent, green, 0.50), orange = is_hex(raw.orange) and raw.orange or M.blend_hex(urgent, yellow, 0.55), urgent = urgent,
  }
end

function M.read_active_colors_json()
  local exp = vim.g.matugen_colors_path or vim.env.OMARCHY_COLORS_JSON
  local paths = exp and { exp } or { home .. "/.config/quickshell/colors.json", home .. "/.cache/theme/colors.json", home .. "/.config/current-theme/colors.json", home .. "/.config/omarchy/current/colors.json" }
  local best, best_mt = nil, -1
  for _, p in ipairs(paths) do local d, mt = read_json(p); if d and is_hex(d.bg) and is_hex(d.fg) and mt > best_mt then best, best_mt = d, mt end end
  return best
end

function M.load_slug_palette(slug)
  local active = M.read_active_colors_json(); if active and active.name == slug then return active end
  local cat = read_palettes(); return (cat and cat[slug]) or M.builtin[slug]
end

function M.render_highlights(raw_palette, colors_name)
  vim.cmd("hi clear"); if vim.fn.exists("syntax_on") == 1 then vim.cmd("syntax reset") end
  local c = M.normalize_palette(raw_palette)
  vim.o.background, vim.g.colors_name = c.variant, colors_name or "matugen"
  local afg, yfg, ofg, rfg = fg_on(c.accent), fg_on(c.yellow), fg_on(c.orange), fg_on(c.red)
  local vis = { bg = c.visual }; if M.lum_distance(c.fg, c.visual) < 65 then vis.fg = fg_on(c.visual) end
  for k, v in pairs({
    Normal = { fg = c.fg, bg = c.bg }, NormalNC = { fg = c.fg_dim, bg = c.bg }, NormalFloat = { fg = c.fg, bg = c.surface }, FloatBorder = { fg = c.border, bg = c.surface },
    FloatTitle = { fg = afg, bg = c.accent, bold = true }, Cursor = { fg = afg, bg = c.accent }, CursorLine = { bg = c.cursorline }, CursorColumn = { bg = c.cursorline },
    CursorLineNr = { fg = c.accent, bold = true }, LineNr = { fg = c.muted }, LineNrAbove = { fg = c.muted }, LineNrBelow = { fg = c.muted }, SignColumn = { fg = c.muted, bg = c.bg },
    EndOfBuffer = { fg = c.bg, bg = c.bg }, ColorColumn = { bg = c.surface }, Visual = vis, VisualNOS = vis, Search = { fg = yfg, bg = c.yellow, bold = true },
    IncSearch = { fg = ofg, bg = c.orange, bold = true }, CurSearch = { fg = afg, bg = c.accent, bold = true }, Substitute = { fg = rfg, bg = c.red, bold = true },
    MatchParen = { fg = c.accent, bg = c.select_row, bold = true }, VertSplit = { fg = c.border }, WinSeparator = { fg = c.border }, StatusLine = { fg = c.fg, bg = c.surface },
    StatusLineNC = { fg = c.muted, bg = c.bg_alt }, TabLine = { fg = c.muted, bg = c.bg_alt }, TabLineFill = { bg = c.bg_alt }, TabLineSel = { fg = c.fg, bg = c.bg, bold = true },
    WinBar = { fg = c.fg_dim, bg = c.bg }, WinBarNC = { fg = c.muted, bg = c.bg }, Pmenu = { fg = c.fg, bg = c.surface }, PmenuSel = { fg = afg, bg = c.accent, bold = true },
    PmenuSbar = { bg = c.surface_alt }, PmenuThumb = { bg = c.muted }, Folded = { fg = c.fg_dim, bg = c.surface }, FoldColumn = { fg = c.muted, bg = c.bg }, NonText = { fg = c.border },
    Whitespace = { fg = c.border }, SpecialKey = { fg = c.muted }, Directory = { fg = c.accent, bold = true }, Title = { fg = c.accent, bold = true }, ErrorMsg = { fg = c.urgent, bold = true },
    WarningMsg = { fg = c.yellow, bold = true }, MoreMsg = { fg = c.green }, Question = { fg = c.cyan }, Conceal = { fg = c.muted },
    LspReferenceText = { bg = c.lsp_ref, bold = true }, LspReferenceRead = { bg = c.lsp_ref, bold = true }, LspReferenceWrite = { bg = c.lsp_ref, underline = true, bold = true },
    IlluminatedWordText = { link = "LspReferenceText" }, IlluminatedWordRead = { link = "LspReferenceRead" }, IlluminatedWordWrite = { link = "LspReferenceWrite" },
    Comment = { fg = c.muted, italic = true }, Constant = { fg = c.orange }, String = { fg = c.green }, Character = { fg = c.green }, Number = { fg = c.orange },
    Boolean = { fg = c.orange, bold = true }, Float = { fg = c.orange }, Identifier = { fg = c.fg }, Function = { fg = c.blue }, Statement = { fg = c.magenta },
    Conditional = { fg = c.magenta }, Repeat = { fg = c.magenta }, Label = { fg = c.accent_alt }, Operator = { fg = c.cyan }, Keyword = { fg = c.magenta, italic = true },
    Exception = { fg = c.red }, PreProc = { fg = c.cyan }, Include = { fg = c.magenta }, Define = { fg = c.magenta }, Macro = { fg = c.cyan }, Type = { fg = c.yellow },
    StorageClass = { fg = c.magenta }, Structure = { fg = c.yellow }, Typedef = { fg = c.yellow }, Special = { fg = c.cyan }, Delimiter = { fg = c.fg_dim },
    Underlined = { underline = true }, Todo = { fg = yfg, bg = c.yellow, bold = true }, Error = { fg = c.urgent }, ["@variable"] = { fg = c.fg }, ["@variable.builtin"] = { fg = c.red, italic = true },
    ["@variable.parameter"] = { fg = c.fg_dim }, ["@variable.member"] = { fg = c.cyan }, ["@property"] = { fg = c.cyan }, ["@constant"] = { link = "Constant" },
    ["@constant.builtin"] = { fg = c.orange, bold = true }, ["@module"] = { fg = c.yellow }, ["@string"] = { link = "String" }, ["@string.escape"] = { fg = c.magenta },
    ["@function"] = { link = "Function" }, ["@function.builtin"] = { fg = c.cyan }, ["@function.method"] = { fg = c.blue }, ["@constructor"] = { fg = c.yellow },
    ["@keyword"] = { link = "Keyword" }, ["@keyword.return"] = { fg = c.red, italic = true }, ["@keyword.function"] = { fg = c.magenta }, ["@type"] = { link = "Type" },
    ["@type.builtin"] = { fg = c.yellow, italic = true }, ["@operator"] = { link = "Operator" }, ["@punctuation.delimiter"] = { fg = c.fg_dim }, ["@punctuation.bracket"] = { fg = c.fg_dim },
    ["@tag"] = { fg = c.accent }, ["@tag.attribute"] = { fg = c.yellow }, ["@tag.delimiter"] = { fg = c.muted }, DiagnosticError = { fg = c.urgent }, DiagnosticWarn = { fg = c.yellow },
    DiagnosticInfo = { fg = c.cyan }, DiagnosticHint = { fg = c.accent_alt }, DiagnosticOk = { fg = c.green }, DiagnosticUnderlineError = { undercurl = true, sp = c.urgent },
    DiagnosticUnderlineWarn = { undercurl = true, sp = c.yellow }, DiagnosticUnderlineInfo = { undercurl = true, sp = c.cyan }, DiagnosticUnderlineHint = { undercurl = true, sp = c.accent_alt },
    DiffAdd = { bg = M.blend_hex(c.green, c.bg, 0.18) }, DiffChange = { bg = M.blend_hex(c.blue, c.bg, 0.16) }, DiffDelete = { fg = c.red, bg = M.blend_hex(c.red, c.bg, 0.16) },
    DiffText = { bg = c.visual, bold = true }, GitSignsAdd = { fg = c.green }, GitSignsChange = { fg = c.yellow }, GitSignsDelete = { fg = c.red },
    SnacksDashboardHeader = { fg = c.accent, bold = true }, SnacksDashboardIcon = { fg = c.accent }, SnacksDashboardKey = { fg = c.accent_alt, bold = true },
    SnacksDashboardDesc = { fg = c.fg_dim }, SnacksDashboardFooter = { fg = c.muted, italic = true }, SnacksDashboardSpecial = { fg = c.accent, bold = true },
    SnacksPickerListCursorLine = { bg = c.select_row, bold = true }, SnacksPickerPreviewCursorLine = { bg = c.select_row, bold = true },
    NeoTreeNormal = { fg = c.fg_dim, bg = c.bg_alt }, NeoTreeNormalNC = { fg = c.fg_dim, bg = c.bg_alt }, NeoTreeCursorLine = { bg = c.select_row, bold = true },
    NeoTreeWinSeparator = { fg = c.border, bg = c.bg_alt }, NeoTreeDirectoryName = { fg = c.accent }, NeoTreeDirectoryIcon = { fg = c.accent }, NeoTreeRootName = { fg = c.accent, bold = true },
    NeoTreeGitModified = { fg = c.yellow }, NeoTreeGitAdded = { fg = c.green }, NeoTreeGitDeleted = { fg = c.red }, TelescopeNormal = { fg = c.fg, bg = c.bg_alt },
    TelescopeBorder = { fg = c.border, bg = c.bg_alt }, TelescopePromptNormal = { fg = c.fg, bg = c.surface }, TelescopePromptBorder = { fg = c.surface, bg = c.surface },
    TelescopePromptTitle = { fg = afg, bg = c.accent, bold = true }, TelescopeSelection = { fg = c.fg, bg = c.select_row, bold = true }, TelescopeSelectionCaret = { fg = c.accent, bg = c.select_row, bold = true },
    TelescopeMatching = { fg = c.accent, bold = true }, WhichKey = { fg = c.accent, bold = true }, WhichKeyGroup = { fg = c.magenta }, WhichKeyDesc = { fg = c.fg_dim },
    NoiceCmdlinePopupBorder = { fg = c.accent }, NoiceCmdlineIcon = { fg = c.accent }, BlinkCmpMenu = { fg = c.fg, bg = c.surface }, BlinkCmpMenuBorder = { fg = c.border, bg = c.surface },
    BlinkCmpMenuSelection = { fg = afg, bg = c.accent, bold = true }, BufferLineFill = { bg = c.bg_alt },
  }) do vim.api.nvim_set_hl(0, k, v) end
  for i, col in ipairs({ c.surface, c.red, c.green, c.yellow, c.blue, c.magenta, c.cyan, c.fg_dim, c.muted, c.red, c.green, c.yellow, c.blue, c.magenta, c.cyan, c.fg }) do vim.g["terminal_color_" .. (i - 1)] = col end
end

function M.apply_slug(slug) M.render_highlights(M.load_slug_palette(slug), slug) end
function M.apply_active_matugen() M.render_highlights(M.read_active_colors_json(), "matugen") end
function M.apply(slug) if not slug or slug == "matugen" then M.apply_active_matugen() else M.apply_slug(slug) end end
return M
