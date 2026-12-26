-- NvChad-style live-preview Theme Switcher + 25-Theme Omarchy & Matugen live sync (~240 LOC)
local M, uv = {}, vim.uv or vim.loop
local HOME = (uv.os_homedir and uv.os_homedir()) or vim.env.HOME or vim.fn.expand("~")
local P = require("custom.omarchy_palettes")

M.saved_theme_path, M.theme_json_path = vim.fn.stdpath("config") .. "/lua/config/saved_theme.lua", vim.fn.stdpath("config") .. "/theme-state.json"
M.default_color_paths = { HOME .. "/.config/quickshell/colors.json", HOME .. "/.cache/theme/colors.json", HOME .. "/.config/current-theme/colors.json", HOME .. "/.config/omarchy/current/colors.json" }
M.omarchy_colors_path, M.custom_colors_path = M.default_color_paths[1], nil
M.state = { initialized = false, mode = "omarchy", theme = "omarchy", colorscheme = "tokyonight-night", background = "dark", previewing = false }
M._watchers, M._debounce_timer = {}, nil

local SPECS = {
  { "matugen", "matugen", "Matugen Dynamic (Wallpaper)", "dark", "Dynamic", "" },
  { "tokyonight-night", "tokyonight-night", "Tokyo Night", "dark", "Tokyo Night" }, { "tokyonight-storm", "tokyonight-storm", "Tokyo Night Storm", "dark", "Tokyo Night" },
  { "tokyonight-moon", "tokyonight-moon", "Tokyo Night Moon", "dark", "Tokyo Night" }, { "tokyonight-day", "tokyonight-day", "Tokyo Night Day", "light", "Tokyo Night" },
  { "catppuccin-mocha", "catppuccin-mocha", "Catppuccin Mocha", "dark", "Catppuccin" }, { "catppuccin-macchiato", "catppuccin-macchiato", "Catppuccin Macchiato", "dark", "Catppuccin" },
  { "catppuccin-frappe", "catppuccin-frappe", "Catppuccin Frappe", "dark", "Catppuccin" }, { "catppuccin-latte", "catppuccin-latte", "Catppuccin Latte", "light", "Catppuccin" },
  { "rose-pine", "rose-pine", "Rose Pine", "dark", "Rose Pine" }, { "rose-pine-moon", "rose-pine-moon", "Rose Pine Moon", "dark", "Rose Pine" },
  { "rose-pine-dawn", "rose-pine-dawn", "Rose Pine Dawn", "light", "Rose Pine" }, { "kanagawa-wave", "kanagawa-wave", "Kanagawa Wave", "dark", "Kanagawa" },
  { "kanagawa-dragon", "kanagawa-dragon", "Kanagawa Dragon", "dark", "Kanagawa" }, { "kanagawa-lotus", "kanagawa-lotus", "Kanagawa Lotus", "light", "Kanagawa" },
  { "gruvbox", "gruvbox", "Gruvbox Dark", "dark", "Gruvbox" }, { "gruvbox-light", "gruvbox", "Gruvbox Light", "light", "Gruvbox" },
  { "everforest", "everforest", "Everforest Dark", "dark", "Everforest" }, { "everforest-light", "everforest", "Everforest Light", "light", "Everforest" },
  { "nord", "nord", "Nord", "dark", "Nord" }, { "nordic", "nordic", "Nordic", "dark", "Nord" },
  { "oxocarbon", "oxocarbon", "Oxocarbon (Matte Black)", "dark", "Omarchy" }, { "bamboo", "bamboo", "Bamboo (Osaka Jade)", "dark", "Omarchy" },
  { "bamboo-light", "bamboo-light", "Bamboo Light", "light", "Omarchy" }, { "monokai-pro-ristretto", "monokai-pro-ristretto", "Monokai Pro Ristretto", "dark", "Omarchy" },
  { "monokai-pro", "monokai-pro", "Monokai Pro", "dark", "Omarchy" }, { "flexoki-dark", "flexoki-dark", "Flexoki Dark", "dark", "Flexoki" },
  { "flexoki-light", "flexoki-light", "Flexoki Light", "light", "Flexoki" }, { "afterglow", "afterglow", "Afterglow", "dark", "Omarchy" },
  { "anduril-bluechip", "anduril-bluechip", "Anduril Bluechip", "dark", "Omarchy" }, { "blueberry-dark", "blueberry-dark", "Blueberry Dark", "dark", "Omarchy" },
  { "chaos-theory", "chaos-theory", "Chaos Theory", "dark", "Omarchy" }, { "ethereal", "ethereal", "Ethereal", "dark", "Omarchy" },
  { "hackerman", "hackerman", "Hackerman", "dark", "Omarchy" }, { "jade-horse", "jade-horse", "Jade Horse", "dark", "Omarchy" },
  { "last-horizon", "last-horizon", "Last Horizon", "dark", "Omarchy" }, { "lumon", "lumon", "Lumon", "dark", "Omarchy" },
  { "lupine", "lupine", "Lupine", "light", "Omarchy" }, { "miasma", "miasma", "Miasma", "dark", "Omarchy" },
  { "solitude", "solitude", "Solitude", "dark", "Omarchy" }, { "starship", "starship", "Starship", "dark", "Omarchy" },
  { "vantablack", "vantablack", "Vantablack", "dark", "Omarchy" }, { "white", "white", "White", "light", "Omarchy" },
  { "carbonfox", "carbonfox", "Carbonfox", "dark", "Nightfox" }, { "nightfox", "nightfox", "Nightfox", "dark", "Nightfox" },
  { "nordfox", "nordfox", "Nordfox", "dark", "Nightfox" }, { "terafox", "terafox", "Terafox", "dark", "Nightfox" },
  { "dawnfox", "dawnfox", "Dawnfox", "light", "Nightfox" }, { "onedark", "onedark", "OneDark", "dark", "OneDark" },
  { "onedark_vivid", "onedark_vivid", "OneDark Vivid", "dark", "OneDark" }, { "onedark_dark", "onedark_dark", "OneDark Deep", "dark", "OneDark" },
  { "onelight", "onelight", "OneLight", "light", "OneDark" },
}

M.themes, M.slug_to_theme = {}, {}
local known_cs = { matugen = true }
for _, s in ipairs(SPECS) do
  local e = { id = s[1], name = s[2], colorscheme = s[2], label = s[3], background = s[4], family = s[5], icon = s[6] or (s[4] == "light" and "" or "") }
  M.themes[#M.themes + 1], M.slug_to_theme[e.id], known_cs[e.colorscheme] = e, { colorscheme = e.colorscheme, background = e.background }, true
end
for a, t in pairs({ dynamic = "matugen", ["tokyo-night"] = "tokyonight-night", tokyonight = "tokyonight-night", catppuccin = "catppuccin-mocha", ["gruvbox-dark"] = "gruvbox", kanagawa = "kanagawa-wave", ["matte-black"] = "oxocarbon", ["osaka-jade"] = "bamboo", ristretto = "monokai-pro-ristretto", ["monokai-pro"] = "monokai-pro-ristretto", flexoki = "flexoki-dark", chaos_theory = "chaos-theory", blueberry_dark = "blueberry-dark", rose_pine_moon = "rose-pine-moon" }) do
  M.slug_to_theme[a] = M.slug_to_theme[t]
end

local function is_hex(s) return type(s) == "string" and s:match("^#%x%x%x%x%x%x$") ~= nil end
local function int_hex(n) return type(n) == "number" and string.format("#%06x", n) or nil end
local function mtime_ns(st) return st and st.mtime and ((st.mtime.sec or 0) * 1e9 + (st.mtime.nsec or 0)) or 0 end
local function cs_exists(n) return type(n) == "string" and n ~= "" and (known_cs[n] or vim.tbl_contains(vim.fn.getcompletion(n, "color"), n)) end
local function hl_color(names, attr, fb)
  for _, name in ipairs(names) do local ok, hl = pcall(vim.api.nvim_get_hl, 0, { name = name, link = false }); if ok and hl and hl[attr] then return int_hex(hl[attr]) end end
  return fb
end

function M.sync_picker_highlights()
  local light = vim.o.background == "light"
  local bg, fg = hl_color({ "Normal", "NormalFloat" }, "bg", light and "#eff1f5" or "#1a1b26"), hl_color({ "Normal", "NormalFloat" }, "fg", light and "#4c4f69" or "#c0caf5")
  local muted, acc = hl_color({ "Comment", "NonText" }, "fg", light and "#8c8fa1" or "#6b7089"), hl_color({ "Function", "Special", "Directory", "Identifier" }, "fg", light and "#1e66f5" or "#7aa2f7")
  local panel = P.shift_hex(bg, light and -10 or -8)
  local prompt, sel = P.shift_hex(panel, light and -10 or 14), P.blend_hex(acc, panel, light and 0.16 or 0.22)
  for k, v in pairs({
    NvThemeResultsNormal = { bg = panel, fg = fg }, NvThemeResultsBorder = { bg = panel, fg = panel }, NvThemeResultsTitle = { bg = panel, fg = muted, italic = true },
    NvThemePromptNormal = { bg = prompt, fg = fg }, NvThemePromptBorder = { bg = prompt, fg = prompt }, NvThemePromptTitle = { bg = acc, fg = light and "#ffffff" or panel, bold = true },
    NvThemePromptPrefix = { bg = prompt, fg = acc, bold = true }, NvThemeSelection = { bg = sel, fg = fg, bold = true }, NvThemeSelectionCaret = { bg = sel, fg = acc, bold = true },
    NvThemeMatching = { fg = acc, bold = true }, NvThemeActive = { fg = hl_color({ "String", "DiagnosticOk" }, "fg", light and "#40a02b" or "#9ece6a"), bold = true },
    NvThemeDarkTag = { fg = muted }, NvThemeLightTag = { fg = hl_color({ "WarningMsg", "Constant" }, "fg", light and "#df8e1d" or "#e0af68") }, NvThemeAutoTag = { fg = acc, bold = true },
  }) do vim.api.nvim_set_hl(0, k, v) end
end

function M.ensure_visual_highlight()
  local light = vim.o.background == "light"
  local nbg, nfg = hl_color({ "Normal", "NormalFloat" }, "bg", light and "#eff1f5" or "#1a1b26"), hl_color({ "Normal", "NormalFloat" }, "fg", light and "#4c4f69" or "#c0caf5")
  local clbg, acc = hl_color({ "CursorLine" }, "bg", nil), hl_color({ "Function", "Special", "Directory", "Identifier" }, "fg", light and "#1e66f5" or "#7aa2f7")
  local ok, vis = pcall(vim.api.nvim_get_hl, 0, { name = "Visual", link = false }); vis = ok and vis or {}
  if vis.reverse then return end
  local vbg = int_hex(vis.bg)
  if not vbg or P.rgb_distance(vbg, nbg) < 42 or P.lum_distance(vbg, nbg) < 24 or (clbg and P.rgb_distance(vbg, clbg) < 26) then
    local boosted = P.compute_visual_bg(nbg, clbg, acc, light)
    local upd = vim.tbl_extend("force", vis, { bg = boosted })
    if P.lum_distance(nfg, boosted) < 65 and not vis.fg then upd.fg = P.luminance(boosted) > 138 and "#11131a" or "#f5f7ff" end
    vim.api.nvim_set_hl(0, "Visual", upd); vim.api.nvim_set_hl(0, "VisualNOS", upd)
  end
end

local function write_atomic(path, content)
  vim.fn.mkdir(vim.fn.fnamemodify(path, ":h"), "p")
  local tmp = string.format("%s.tmp.%d.%d", path, uv.os_getpid(), uv.hrtime())
  local f, err = io.open(tmp, "w"); if not f then return false, err end
  f:write(content); f:flush(); f:close()
  local ok, rerr = uv.fs_rename(tmp, path); if not ok then pcall(os.remove, tmp); return false, rerr end
  return true
end

function M.load_saved_state()
  if uv.fs_stat(M.saved_theme_path) then local ok, d = pcall(dofile, M.saved_theme_path); if ok and type(d) == "table" and d.mode then package.loaded["config.saved_theme"] = d; return d end end
  return { mode = "omarchy", theme = "omarchy" }
end

function M.save_state(data)
  local manual = data.mode == "manual"
  local n = { mode = manual and "manual" or "omarchy", theme = data.theme or (manual and data.colorscheme or "omarchy"), colorscheme = manual and data.colorscheme or nil, background = manual and (data.background or "dark") or nil }
  local ok, err = write_atomic(M.saved_theme_path, string.format("-- Persisted theme state\nreturn {\n  mode = %q,\n  theme = %q,\n  colorscheme = %s,\n  background = %s,\n}\n", n.mode, n.theme, n.colorscheme and string.format("%q", n.colorscheme) or "nil", n.background and string.format("%q", n.background) or "nil"))
  package.loaded["config.saved_theme"] = n
  local okj, enc = pcall(vim.json.encode, n); if okj then pcall(write_atomic, M.theme_json_path, enc .. "\n") end
  return ok, err
end

function M.get_watched_color_paths()
  if vim.env.OMARCHY_COLORS_JSON and vim.env.OMARCHY_COLORS_JSON ~= "" then return { vim.env.OMARCHY_COLORS_JSON } end
  if M.custom_colors_path and M.custom_colors_path ~= "" then return { M.custom_colors_path } end
  return M.default_color_paths
end
function M.get_omarchy_colors_path() return M.get_watched_color_paths()[1] end
function M.set_omarchy_path(p)
  if not p or p == "" or vim.tbl_contains(M.default_color_paths, p) then M.custom_colors_path, vim.g.matugen_colors_path, M.omarchy_colors_path = nil, nil, M.default_color_paths[1]
  else M.custom_colors_path, vim.g.matugen_colors_path, M.omarchy_colors_path = p, p, p end
  M.state.omarchy_signature = nil; if M.state.initialized then M.start_watcher() end
end

local DYN = { matugen = true, dynamic = true, omarchy = true, aether = true }

function M.read_omarchy_colors(custom_path)
  local data, best_raw, best_path, best_mt = nil, nil, nil, -1
  for _, p in ipairs(custom_path and { custom_path } or M.get_watched_color_paths()) do
    local st = uv.fs_stat(p)
    if st then local f = io.open(p, "r"); if f then local raw = f:read("*a"); f:close(); local ok, d = pcall(vim.json.decode, raw or ""); if ok and type(d) == "table" and mtime_ns(st) > best_mt then data, best_raw, best_path, best_mt = d, raw, p, mtime_ns(st) end end end
  end
  if not data then return { colorscheme = "tokyonight-night", background = "dark", slug = "tokyo-night", display_name = "Tokyo Night", fallback = true, palette_sig = "fallback" } end
  local cand, slug = type(data.neovim_colorscheme) == "string" and vim.trim(data.neovim_colorscheme) or nil, type(data.name) == "string" and vim.trim(data.name) or nil
  local has_hex, lookup = is_hex(data.bg) and is_hex(data.fg), slug and M.slug_to_theme[slug] or nil
  local bg = (data.variant == "light" or data.variant == "dark") and data.variant or (lookup and lookup.background) or (is_hex(data.bg) and (P.luminance(data.bg) > 140 and "light" or "dark") or "dark")
  local is_dyn = data.dynamic == true or data.mode == "matugen" or data.source == "matugen" or slug == "matugen" or slug == "dynamic" or slug == "wallpaper"
    or (has_hex and (not cand or cand == "") and not lookup) or (has_hex and cand and not DYN[cand] and not cs_exists(cand) and not lookup) or (DYN[cand or ""] and has_hex and not lookup)
  local cs
  if slug and P.builtin[slug] ~= nil then vim.g.matugen_colors_path, cs = best_path, slug
  elseif is_dyn then vim.g.matugen_colors_path, cs, slug = best_path, "matugen", slug or "matugen"
  elseif DYN[cand or ""] and lookup then
    cs = lookup.colorscheme; if P.builtin[cs] ~= nil or cs == "matugen" then vim.g.matugen_colors_path = best_path elseif not M.custom_colors_path then vim.g.matugen_colors_path = nil end
  else
    if not M.custom_colors_path then vim.g.matugen_colors_path = nil end
    slug = slug or "tokyo-night"; if slug == "ristretto" and cand == "monokai-pro" then cand = "monokai-pro-ristretto" end
    cs = (cand and cs_exists(cand) and cand) or (lookup and cs_exists(lookup.colorscheme) and lookup.colorscheme) or (cand and M.slug_to_theme[cand] and M.slug_to_theme[cand].colorscheme) or (has_hex and "matugen") or "tokyonight-night"
    if cs == "matugen" then vim.g.matugen_colors_path = best_path end
  end
  local sig = table.concat({ slug or "", cs, bg, tostring(data.bg or ""), tostring(data.surface or ""), tostring(data.fg or ""), tostring(data.accent or ""), tostring(data.urgent or "") }, "|")
  return { colorscheme = cs, background = bg, slug = slug or cs, display_name = type(data.display_name) == "string" and data.display_name or (cs == "matugen" and "Matugen Dynamic" or (slug or cs)), fallback = false, palette_sig = sig, source_path = best_path, raw = best_raw }
end

local function refresh_ui()
  pcall(M.ensure_visual_highlight)
  if package.loaded["bufferline"] and type(_G.nvim_bufferline) == "function" then pcall(_G.nvim_bufferline) end
  if package.loaded["lualine"] then pcall(function() require("lualine").refresh({ place = { "statusline", "tabline", "winbar" } }) end) end
  pcall(M.sync_picker_highlights)
end

function M.apply_colorscheme(cs, background, opts)
  opts = opts or {}; local bg = background == "light" and "light" or "dark"
  if vim.o.background ~= bg then vim.o.background = bg end
  local ok, err = pcall(vim.cmd.colorscheme, cs)
  if not ok then
    if opts.strict then return false, tostring(err) end
    vim.o.background = "dark"; pcall(vim.cmd.colorscheme, "tokyonight-night"); refresh_ui(); return false, tostring(err)
  end
  if cs ~= "matugen" and P.builtin[cs] == nil and vim.o.background ~= bg then vim.o.background = bg end
  M.state.colorscheme, M.state.background = cs, (vim.o.background == "light" and "light" or "dark"); refresh_ui(); return true
end

function M.sync_omarchy(opts)
  opts = opts or {}; local res = M.read_omarchy_colors()
  if not opts.force and M.state.omarchy_signature == res.palette_sig and M.state.colorscheme == res.colorscheme and vim.o.background == res.background then return res end
  M.state.omarchy_signature, M.state.omarchy_slug = res.palette_sig, res.slug; M.apply_colorscheme(res.colorscheme, res.background)
  if opts.notify then vim.notify(" Synced to NixOS system theme: " .. res.colorscheme .. " (" .. res.display_name .. ")", vim.log.levels.INFO, { title = "NixOS Theme Switcher" }) end
  return res
end

local function close_h(h) if h then pcall(function() h:stop(); if not h:is_closing() then h:close() end end) end end
function M.stop_watcher() for k, e in pairs(M._watchers) do close_h(e and e.handle); M._watchers[k] = nil end; close_h(M._debounce_timer); M._debounce_timer = nil end
local function schedule_reload()
  M._debounce_timer = M._debounce_timer or uv.new_timer()
  if M._debounce_timer then M._debounce_timer:stop(); M._debounce_timer:start(50, 0, vim.schedule_wrap(function() M.ensure_watchers(); if M.state.mode == "omarchy" and not M.state.previewing then M.sync_omarchy({ force = false, notify = false }) end end)) end
end
local function watch_dir(key, dir, flt)
  if not uv.fs_stat(dir) then if M._watchers[key] then close_h(M._watchers[key].handle); M._watchers[key] = nil end; return false end
  local real = uv.fs_realpath(dir) or dir; if M._watchers[key] and M._watchers[key].real == real then return true end
  if M._watchers[key] then close_h(M._watchers[key].handle); M._watchers[key] = nil end
  local h = uv.new_fs_event()
  if h and h:start(dir, {}, function(err, fn) if not err and (not flt or flt(fn)) then schedule_reload() end end) == 0 then M._watchers[key] = { handle = h, real = real }; return true end
  close_h(h); return false
end
local function flt_colors(fn) return not fn or fn:find("colors") ~= nil or fn:find("theme") ~= nil or fn == "current" end

function M.ensure_watchers()
  local active = {}
  for i, cp in ipairs(M.get_watched_color_paths()) do
    local tdir = vim.fn.fnamemodify(cp, ":h")
    local pdir, base = vim.fn.fnamemodify(tdir, ":h"), vim.fn.fnamemodify(tdir, ":t")
    local kt, kp = "t_" .. i .. "_" .. tdir, "p_" .. i .. "_" .. pdir
    if watch_dir(kt, tdir, flt_colors) then active[kt] = true; if (base == "current" or base == "current-theme") and watch_dir(kp, pdir, flt_colors) then active[kp] = true end
    elseif watch_dir(kp, pdir, function(fn) return not fn or fn == base end) then active[kp] = true end
  end
  for k, e in pairs(M._watchers) do if not active[k] then close_h(e.handle); M._watchers[k] = nil end end
end
function M.start_watcher() M.stop_watcher(); M.ensure_watchers() end

function M.setup()
  vim.api.nvim_create_autocmd("ColorScheme", { group = vim.api.nvim_create_augroup("nixos_visual_contrast_guard", { clear = true }), callback = function() pcall(M.ensure_visual_highlight) end })
  local saved = M.load_saved_state()
  if saved.mode == "manual" and saved.colorscheme then M.state.mode, M.state.theme = "manual", saved.theme or saved.colorscheme; M.apply_colorscheme(saved.colorscheme, saved.background or "dark")
  else M.state.mode, M.state.theme = "omarchy", "omarchy"; M.sync_omarchy({ force = true, notify = false }) end
  M.state.initialized = true; M.start_watcher()
end

function M.enable_omarchy_sync(opts)
  opts = opts or {}; M.state.mode, M.state.theme = "omarchy", "omarchy"; M.save_state({ mode = "omarchy", theme = "omarchy" }); M.ensure_watchers()
  return M.sync_omarchy({ force = true, notify = opts.notify ~= false })
end

function M.set_theme(target, opts)
  opts = opts or {}
  if not target or target == "" or target == "omarchy" or target == "nixos" then
    if opts.persist == false then M.state.mode, M.state.theme = "omarchy", "omarchy"; return M.sync_omarchy({ force = true, notify = opts.notify }) end
    return M.enable_omarchy_sync({ notify = opts.notify })
  end
  local m
  for _, e in ipairs(M.themes) do if e.id == target then m = e; break end end
  if not m then for _, e in ipairs(M.themes) do if e.colorscheme == target and (not opts.background or e.background == opts.background) then m = e; break end end end
  local cs, bg, tid = m and m.colorscheme or target, opts.background or (m and m.background) or "dark", m and m.id or target
  local ok, err = M.apply_colorscheme(cs, bg, { strict = true })
  if not ok then if opts.notify ~= false then vim.notify("Unknown colorscheme: " .. tostring(cs), vim.log.levels.ERROR) end; return false, err end
  M.state.mode, M.state.theme = "manual", tid
  if opts.persist ~= false then M.save_state({ mode = "manual", theme = tid, colorscheme = cs, background = bg }) end
  if opts.notify then vim.notify(" Theme set to " .. (m and m.label or cs) .. " (" .. bg .. ")", vim.log.levels.INFO, { title = "NixOS Theme Switcher" }) end
  return true
end

function M.cycle(step)
  local idx, cur = 0, M.state.colorscheme or vim.g.colors_name
  for i, e in ipairs(M.themes) do if e.colorscheme == cur and e.background == vim.o.background then idx = i; break end end
  local t = M.themes[((idx - 1 + (step or 1)) % #M.themes) + 1]; M.set_theme(t.id, { background = t.background, persist = true, notify = true })
end
function M.statusline_badge() local cs = M.state.colorscheme or vim.g.colors_name; return M.state.mode == "omarchy" and (" " .. (cs or "nixos")) or (" · " .. (cs or "theme")) end

function M.get_picker_entries()
  local om = M.read_omarchy_colors()
  local out = { { index = 1, id = "omarchy", mode = "omarchy", label = " NixOS System Theme Sync (Auto)", colorscheme = om.colorscheme, background = om.background, tag = "Auto · " .. om.slug, icon = "", active = (M.state.mode == "omarchy") } }
  local acs = M.state.colorscheme or vim.g.colors_name
  for _, t in ipairs(M.themes) do out[#out + 1] = { index = #out + 1, id = t.id, mode = "manual", name = t.name, colorscheme = t.colorscheme, label = t.label, background = t.background, tag = t.background == "light" and "Light" or "Dark", icon = t.icon, family = t.family, active = (M.state.mode == "manual" and acs == t.colorscheme and vim.o.background == t.background) } end
  return out
end

function M.open(opts)
  opts = opts or {}; if not pcall(require, "telescope") then return vim.notify("telescope.nvim unavailable", vim.log.levels.ERROR) end
  local pickers, finders, conf = require("telescope.pickers"), require("telescope.finders"), require("telescope.config").values
  local actions, action_set, action_state = require("telescope.actions"), require("telescope.actions.set"), require("telescope.actions.state")
  local displayer = require("telescope.pickers.entry_display").create({ separator = " ", items = { { width = 2 }, { width = 32 }, { remaining = true } } })
  local entries, def_idx = M.get_picker_entries(), 1; for i, it in ipairs(entries) do if it.active then def_idx = i; break end end
  local snap = { mode = M.state.mode, theme = M.state.theme, colorscheme = M.state.colorscheme or vim.g.colors_name or "tokyonight-night", background = vim.o.background == "light" and "light" or "dark" }
  local confirmed, closed, last_key = false, false, snap.colorscheme .. "|" .. snap.background
  M.sync_picker_highlights(); M.state.previewing = true
  local function on_close() if closed then return end; closed, M.state.previewing = true, false; if not confirmed then vim.schedule(function() M.state.mode, M.state.theme = snap.mode, snap.theme; M.apply_colorscheme(snap.colorscheme, snap.background) end) end end
  local phl = "Normal:NvThemePromptNormal,NormalFloat:NvThemePromptNormal,FloatBorder:NvThemePromptBorder,FloatTitle:NvThemePromptTitle,TelescopePromptNormal:NvThemePromptNormal,TelescopePromptBorder:NvThemePromptBorder,TelescopePromptTitle:NvThemePromptTitle,TelescopePromptPrefix:NvThemePromptPrefix"
  local rhl = "Normal:NvThemeResultsNormal,NormalFloat:NvThemeResultsNormal,FloatBorder:NvThemeResultsBorder,FloatTitle:NvThemeResultsTitle,TelescopeNormal:NvThemeResultsNormal,TelescopeResultsNormal:NvThemeResultsNormal,TelescopeResultsBorder:NvThemeResultsBorder,TelescopeBorder:NvThemeResultsBorder,TelescopeSelection:NvThemeSelection,TelescopeSelectionCaret:NvThemeSelectionCaret,TelescopeMatching:NvThemeMatching"
  local function win_hl(pk)
    if not pk then return end
    for _, w in ipairs({ pk.prompt_win, pk.prompt_border and pk.prompt_border.winid }) do if w and vim.api.nvim_win_is_valid(w) then vim.wo[w].winhighlight = phl end end
    for _, w in ipairs({ pk.results_win, pk.results_border and pk.results_border.winid }) do if w and vim.api.nvim_win_is_valid(w) then vim.wo[w].winhighlight = rhl end end
  end
  local function preview(buf)
    if confirmed or closed or not vim.api.nvim_buf_is_valid(buf) then return end
    local sel = action_state.get_selected_entry(); if not (sel and sel.value) then return end
    local om = sel.value.mode == "omarchy" and M.read_omarchy_colors() or sel.value; local key = om.colorscheme .. "|" .. om.background
    if key ~= last_key then last_key = key; M.apply_colorscheme(om.colorscheme, om.background); win_hl(action_state.get_current_picker(buf)); pcall(vim.cmd.redraw) end
  end
  local picker = pickers.new(opts, {
    prompt_title = "   NixOS Theme Switcher ", results_title = false, previewer = false, prompt_prefix = "   ", selection_caret = "  ", entry_prefix = "   ",
    initial_mode = "insert", sorting_strategy = "ascending", layout_strategy = "vertical", layout_config = { width = 58, height = 20, prompt_position = "top", mirror = true },
    border = true, borderchars = { prompt = { "▀", "▐", "▄", "▌", "▛", "▜", "▟", "▙" }, results = { "▀", "▐", "▄", "▌", "▛", "▜", "▟", "▙" } }, default_selection_index = def_idx,
    finder = finders.new_table({ results = entries, entry_maker = function(it)
      return { value = it, ordinal = table.concat({ it.label or "", it.colorscheme or "", it.tag or "", it.family or "" }, " "), display = function(e)
        local v = e.value; local thl = v.mode == "omarchy" and "NvThemeAutoTag" or (v.background == "light" and "NvThemeLightTag" or "NvThemeDarkTag")
        return displayer({ v.active and { "●", "NvThemeActive" } or { " ", "NvThemeDarkTag" }, { v.mode == "omarchy" and v.label or (v.icon .. "  " .. v.label), v.active and "NvThemeActive" or "NvThemeResultsNormal" }, { "[" .. v.tag .. "]", thl } })
      end }
    end }),
    sorter = conf.generic_sorter(opts), on_complete = { function(self) win_hl(self); if self.prompt_bufnr then vim.schedule(function() preview(self.prompt_bufnr) end) end end },
    attach_mappings = function(buf, map)
      vim.api.nvim_create_autocmd({ "BufDelete", "BufUnload", "BufWipeout" }, { buffer = buf, once = true, callback = on_close })
      local function cancel() actions.close(buf); on_close() end
      action_set.shift_selection:enhance({ post = function() preview(buf) end })
      actions.select_default:replace(function()
        local sel = action_state.get_selected_entry(); confirmed, closed, M.state.previewing = true, true, false; actions.close(buf)
        if sel and sel.value then if sel.value.mode == "omarchy" then M.enable_omarchy_sync({ notify = true }) else M.set_theme(sel.value.id, { background = sel.value.background, persist = true, notify = true }) end end
      end)
      map("i", "<Esc>", cancel); map("i", "<C-c>", cancel); map("i", "<C-j>", actions.move_selection_next); map("i", "<C-k>", actions.move_selection_previous); map("n", "<Esc>", cancel); map("n", "q", cancel)
      return true
    end,
  })
  local orig_close = picker.close_windows; picker.close_windows = function(...) local r = orig_close(...); on_close(); return r end
  picker:find(); win_hl(picker)
end

return M
