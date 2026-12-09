local M = {}

local PACK_CANDIDATES = {
  "nvim/pack.lua",
  ".nvim/pack.lua",
  "tools/nvim/pack.lua",
}

local function find_pack(start_dir)
  local dir = vim.fs.normalize(start_dir)
  while dir and dir ~= "" do
    for _, rel in ipairs(PACK_CANDIDATES) do
      local candidate = dir .. "/" .. rel
      if vim.uv.fs_stat(candidate) then
        return candidate, vim.fs.dirname(candidate)
      end
    end
    local parent = vim.fs.dirname(dir)
    if parent == dir then
      break
    end
    dir = parent
  end
  return nil, nil
end

local function append_specs(dst, src)
  if type(src) ~= "table" then
    return
  end
  if vim.islist(src) then
    for _, item in ipairs(src) do
      table.insert(dst, item)
    end
  else
    table.insert(dst, src)
  end
end

local function resolve_enabled_list(enable, available)
  if enable == true or enable == "*" then
    return available
  end
  if type(enable) ~= "table" then
    return {}
  end
  local out = {}
  for _, name in ipairs(enable) do
    table.insert(out, name)
  end
  return out
end

local function peek_pack_id(pack_path)
  local f = io.open(pack_path, "r")
  if not f then
    return nil
  end
  local head = f:read(512) or ""
  f:close()
  return head:match('id%s*=%s*"([^"]+)"') or head:match("id%s*=%s*'([^']+)'")
end

function M.collect_project_specs(manifest, cwd)
  local projects = manifest.projects
  if type(projects) ~= "table" then
    return {}, nil
  end

  local pack_path, pack_dir = find_pack(cwd or vim.fn.getcwd())
  if not pack_path then
    return {}, nil
  end

  local peek_id = peek_pack_id(pack_path)
  local peek_cfg = (peek_id and projects[peek_id]) or projects["*"]
  if type(peek_cfg) ~= "table" or peek_cfg.enabled == false then
    return {}, nil
  end

  local chunk, load_err
  if peek_cfg.trusted == true then
    chunk, load_err = loadfile(pack_path)
  else
    local ok_read, src = pcall(vim.secure.read, pack_path)
    if not ok_read or not src then
      return {}, nil
    end
    chunk, load_err = load(src, "@" .. pack_path)
  end

  if not chunk then
    vim.notify("project pack load error: " .. tostring(load_err), vim.log.levels.WARN)
    return {}, nil
  end

  local ok_exec, pack = pcall(chunk)
  if not ok_exec or type(pack) ~= "table" or type(pack.id) ~= "string" then
    return {}, nil
  end

  local cfg = projects[pack.id] or projects["*"]
  if type(cfg) ~= "table" or cfg.enabled == false then
    return {}, nil
  end

  local available = pack.default_modules or {}
  local enabled = resolve_enabled_list(cfg.enable, available)
  local specs = {}
  local loaded = {}

  for _, name in ipairs(enabled) do
    local mod_opts = (cfg.opts and cfg.opts[name]) or {}
    local mod_specs
    if type(pack.load) == "function" then
      local ok_mod, res = pcall(pack.load, name, pack_dir, mod_opts)
      if ok_mod and res then
        mod_specs = res
      elseif not ok_mod then
        vim.notify("project pack module '" .. name .. "' failed: " .. tostring(res), vim.log.levels.WARN)
      end
    end
    if mod_specs then
      append_specs(specs, mod_specs)
      table.insert(loaded, name)
    end
  end

  return specs, { id = pack.id, root = pack_dir, modules = loaded }
end

local function is_enabled(val)
  if type(val) == "function" then
    local ok, res = pcall(val)
    return ok and res == true
  end
  return val == true
end

local function load_module(name)
  local ok, specs = pcall(require, "modules." .. name)
  if not ok then
    return nil
  end
  return specs
end

local function resolve_manifest(base)
  local merged = vim.deepcopy(base or {})
  local ok_local, local_cfg = pcall(require, "config.local")
  if ok_local and type(local_cfg) == "table" then
    merged = vim.tbl_deep_extend("force", merged, local_cfg)
  end
  return merged
end

function M.collect_specs(manifest, cwd)
  manifest = resolve_manifest(manifest)
  local specs = {}
  local ordered = {
    "core",
    "lsp",
    "git",
    "ui",
    "eyecandy",
    "writing",
    "notebook",
    "kb",
    "cp",
  }

  local seen = {}
  for _, name in ipairs(ordered) do
    seen[name] = true
    if manifest.modules and is_enabled(manifest.modules[name]) then
      append_specs(specs, load_module(name))
    end
  end

  if manifest.modules then
    for name, enabled in pairs(manifest.modules) do
      if is_enabled(enabled) and not seen[name] then
        append_specs(specs, load_module(name))
      end
    end
  end

  local project_specs, pack_meta = M.collect_project_specs(manifest, cwd)
  append_specs(specs, project_specs)
  return specs, pack_meta, manifest
end

function M.bootstrap_lazy()
  local lazypath = vim.fn.stdpath("data") .. "/lazy/lazy.nvim"
  if not (vim.uv or vim.loop).fs_stat(lazypath) then
    vim.fn.system({
      "git",
      "clone",
      "--filter=blob:none",
      "https://github.com/folke/lazy.nvim.git",
      "--branch=stable",
      lazypath,
    })
  end
  vim.opt.rtp:prepend(lazypath)
end

function M.setup(manifest)
  M.bootstrap_lazy()
  local specs, pack_meta, resolved = M.collect_specs(manifest)
  vim.g.nvim_manifest = resolved
  vim.g.project_pack = pack_meta

  require("lazy").setup(specs, {
    defaults = { lazy = true },
    performance = {
      rtp = {
        disabled_plugins = {
          "gzip",
          "matchit",
          "matchparen",
          "netrwPlugin",
          "tarPlugin",
          "tohtml",
          "tutor",
          "zipPlugin",
        },
      },
    },
  })
end

return M
