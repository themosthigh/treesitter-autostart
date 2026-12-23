local M = {}

---@class TreesitterAutostartOpts
---@field enable? boolean Enable autostart (default: true)
---@field fileType? "all"|string[] Filetypes to autostart: "all" or a list of filetypes (default: "all")
---@field ensure_installed? string[] Languages/filetypes to ensure are installed on setup (default: {})

---@type TreesitterAutostartOpts
M.defaults = {
  enable = true,
  fileType = "all",
  ensure_installed = {},
}

---@type TreesitterAutostartOpts
M.config = vim.deepcopy(M.defaults)

local AUGROUP = "TreesitterAutostart"

local ignored_buftypes = {
  prompt = true,
  quickfix = true,
  terminal = true,
}

local state = {
  enabled = false,
  allow_all = true,
  ---@type table<string, boolean>
  allowed_ft = {},
  ---@type table<string, table<integer, boolean>>
  installing = {},
  ---@type table<string, boolean>
  failed = {},
}

---@param lang string
---@return boolean
local function has_parser(lang)
  if not lang or lang == "" then
    return false
  end
  local ok, added = pcall(vim.treesitter.language.add, lang)
  return ok and added == true
end

---@param lang string
---@return boolean
local function can_install(lang)
  if not lang or lang == "" then
    return false
  end
  local ok, parsers = pcall(require, "nvim-treesitter.parsers")
  if not ok or type(parsers) ~= "table" then
    return false
  end
  local info = parsers[lang]
  return info ~= nil and info.install_info ~= nil and info.tier ~= 4
end

---@param ft string
---@param lang string
---@return boolean
local function is_allowed_ft(ft, lang)
  if not ft or ft == "" or ft == "bigfile" then
    return false
  end
  if state.allow_all then
    return true
  end
  return state.allowed_ft[ft] == true or state.allowed_ft[lang] == true
end

---@param langs string[]
---@param initial_buf? integer
local function install_langs(langs, initial_buf)
  local ok_ts, ts = pcall(require, "nvim-treesitter")
  if not ok_ts or type(ts.install) ~= "function" then
    return
  end

  local batch = {}
  for _, lang in ipairs(langs) do
    if lang ~= "" and not has_parser(lang) and not state.failed[lang] and can_install(lang) then
      if state.installing[lang] then
        if initial_buf then
          state.installing[lang][initial_buf] = true
        end
      else
        state.installing[lang] = initial_buf and { [initial_buf] = true } or {}
        table.insert(batch, lang)
      end
    end
  end

  if #batch == 0 then
    return
  end

  local ok_install, task = pcall(ts.install, batch)
  if not ok_install or not task or type(task.await) ~= "function" then
    for _, lang in ipairs(batch) do
      state.installing[lang] = nil
      state.failed[lang] = true
    end
    return
  end

  task:await(function(err)
    vim.schedule(function()
      for _, lang in ipairs(batch) do
        local pending_bufs = state.installing[lang] or {}
        state.installing[lang] = nil

        if not err and has_parser(lang) then
          if state.enabled then
            for target_buf in pairs(pending_bufs) do
              if vim.api.nvim_buf_is_valid(target_buf) and vim.api.nvim_buf_is_loaded(target_buf) then
                local current_ft = vim.bo[target_buf].filetype
                if is_allowed_ft(current_ft, lang) and vim.treesitter.language.get_lang(current_ft) == lang then
                  pcall(vim.treesitter.start, target_buf, lang)
                end
              end
            end
          end
        else
          state.failed[lang] = true
        end
      end
    end)
  end)
end

---@param buf integer
local function attach(buf)
  if not state.enabled then
    return
  end

  if not vim.api.nvim_buf_is_valid(buf) or not vim.api.nvim_buf_is_loaded(buf) then
    return
  end

  local buftype = vim.bo[buf].buftype
  if ignored_buftypes[buftype] then
    return
  end

  local ft = vim.bo[buf].filetype
  if not ft or ft == "" or ft == "bigfile" then
    return
  end

  local lang = vim.treesitter.language.get_lang(ft)
  if not lang or lang == "" or not is_allowed_ft(ft, lang) then
    return
  end

  -- Autostart immediately if grammar is present
  if has_parser(lang) then
    pcall(vim.treesitter.start, buf, lang)
    return
  end

  -- Autodownload on normal file mount if grammar is missing
  if buftype ~= "" then
    return
  end

  install_langs({ lang }, buf)
end

---@param opts? TreesitterAutostartOpts
function M.setup(opts)
  M.config = vim.tbl_deep_extend("force", vim.deepcopy(M.defaults), opts or {})
  state.failed = {}

  if M.config.fileType == "all" then
    state.allow_all = true
    state.allowed_ft = {}
  elseif type(M.config.fileType) == "table" then
    state.allow_all = false
    state.allowed_ft = {}
    for _, ft in ipairs(M.config.fileType) do
      state.allowed_ft[ft] = true
    end
  else
    state.allow_all = true
    state.allowed_ft = {}
  end

  local group = vim.api.nvim_create_augroup(AUGROUP, { clear = true })

  if not M.config.enable then
    state.enabled = false
    return
  end

  state.enabled = true

  if type(M.config.ensure_installed) == "table" and #M.config.ensure_installed > 0 then
    local langs = {}
    for _, item in ipairs(M.config.ensure_installed) do
      if type(item) == "string" and item ~= "" then
        table.insert(langs, vim.treesitter.language.get_lang(item) or item)
      end
    end
    install_langs(langs)
  end

  vim.api.nvim_create_autocmd("FileType", {
    group = group,
    desc = "Autostart (and autodownload on file mount) Tree-sitter for valid filetypes",
    callback = function(args)
      attach(args.buf)
    end,
  })

  vim.schedule(function()
    if not state.enabled then
      return
    end
    for _, buf in ipairs(vim.api.nvim_list_bufs()) do
      if vim.api.nvim_buf_is_loaded(buf) and vim.bo[buf].filetype ~= "" then
        attach(buf)
      end
    end
  end)
end

return M
