-- Settings
vim.opt.number         = true
vim.opt.relativenumber = true
vim.opt.signcolumn     = "yes"
vim.opt.wrap           = false
vim.opt.tabstop        = 2
vim.opt.shiftwidth     = 2
vim.opt.expandtab      = true
vim.opt.smartindent    = true
vim.opt.swapfile       = false
vim.opt.undofile       = true
vim.opt.termguicolors  = true
vim.opt.updatetime     = 250
vim.opt.timeoutlen     = 300
vim.opt.completeopt    = { "menu", "menuone", "noselect" }
vim.opt.winborder      = "rounded"
vim.g.mapleader        = " "

-- Keymaps
local map = vim.keymap.set

-- General
map("n", "<leader>o", ":update<CR>",           { desc = "Save" })
map("n", "<leader>w", ":write<CR>",            { desc = "Write" })
map("n", "<leader>C", ":Config<CR>",            { desc = "Config"})
map("n", "<leader>q", ":quit<CR>",             { desc = "Quit" })
map("n", "<leader>m", ":make<CR>",             { desc = "make" })


-- Plugins
map("n", "<leader>O", ":Oil<CR>",              { desc = "Open Oil" })
map("n", "<leader>M", ":Mason<CR>",            { desc = "Open Mason" })
map("n", "<leader>u", vim.cmd.UndotreeToggle,  { desc = "Toggle Undotree" })

-- LSP (buffer-local, set on LspAttach)
vim.api.nvim_create_autocmd("LspAttach", {
  callback = function(ev)
    local opts = { buffer = ev.buf }
    local function lmap(key, fn, desc)
      map("n", key, fn, vim.tbl_extend("force", opts, { desc = desc }))
    end
    lmap("gd",          vim.lsp.buf.definition,                      "Go to definition")
    lmap("K",           vim.lsp.buf.hover,                           "Hover docs")
    lmap("gr",          vim.lsp.buf.references,                      "References")
    lmap("<leader>rn",  vim.lsp.buf.rename,                          "Rename symbol")
    lmap("<leader>ca",  vim.lsp.buf.code_action,                     "Code action")
    lmap("<leader>lf",  function()
      vim.lsp.buf.format({ async = false, timeout_ms = 2000 })
    end, "Format buffer")
    lmap("[d",          vim.diagnostic.goto_prev,                    "Prev diagnostic")
    lmap("]d",          vim.diagnostic.goto_next,                    "Next diagnostic")
    lmap("<leader>e",   vim.diagnostic.open_float,                   "Show diagnostic")
    lmap("<leader>dl",  vim.diagnostic.setloclist,                   "Diagnostic list")
  end,
})

vim.api.nvim_create_user_command('Config', "e ~/.config/nvim/init.lua", {bang = true, desc = "Open init.lua Neovim config"})

-- Bootstrap lazy.nvim
local lazypath = vim.fn.stdpath("data") .. "/lazy/lazy.nvim"
if not vim.uv.fs_stat(lazypath) then
  vim.fn.system({
    "git", "clone", "--filter=blob:none",
    "https://github.com/folke/lazy.nvim.git",
    "--branch=stable",
    lazypath,
  })
end
vim.opt.rtp:prepend(lazypath)

-- Plugins
require("lazy").setup({
  -- Colorscheme
  {
    "sainnhe/everforest",
    lazy     = false,
    priority = 1000,
    config = function()
      vim.o.background = "dark"
      vim.g.everforest_background = "medium"
      vim.g.everforest_enable_italic = 1
      vim.g.everforest_better_performance = 1
      vim.cmd.colorscheme("everforest")
      vim.cmd(":hi statusline guibg=NONE")
    end,
  },

  -- File explorer
  {
    "stevearc/oil.nvim",
    lazy = false,
    config = function()
      require("oil").setup({
        default_file_explorer = true,
        columns      = { "permissions", "size", "mtime" },
        view_options = { show_hidden = true },
      })
    end,
  },

  -- Undo history visualizer
  { "mbbill/undotree" },

  -- Fuzzy finder
  {
    "nvim-telescope/telescope.nvim",
    dependencies = { "nvim-lua/plenary.nvim" },
    config = function()
      local actions = require("telescope.actions")
      local builtin = require("telescope.builtin")
      require("telescope").setup({
        defaults = {
          mappings = {
            i = {
              ["<C-j>"] = actions.move_selection_next,
              ["<C-k>"] = actions.move_selection_previous,
            },
          },
        },
        pickers = {
          find_files = { hidden = true },
        },
      })
      map("n", "<leader>ff", builtin.find_files,           { desc = "Find files" })
      map("n", "<leader>fg", builtin.live_grep,            { desc = "Live grep" })
      map("n", "<leader>fb", builtin.buffers,              { desc = "Buffers" })
      map("n", "<leader>fh", builtin.help_tags,            { desc = "Help tags" })
      map("n", "<leader>fr", builtin.lsp_references,       { desc = "LSP references" })
      map("n", "<leader>fs", builtin.lsp_document_symbols, { desc = "LSP symbols" })
    end,
  },

  -- Icons
  { "nvim-tree/nvim-web-devicons" },

  -- Treesitter
  {
    "nvim-treesitter/nvim-treesitter",
    build = function()
      require("nvim-treesitter.install").update({ with_sync = true })()
    end,
    config = function()
      local ok, configs = pcall(require, "nvim-treesitter.configs")
      if not ok then return end
      configs.setup({
        ensure_installed = {
          "lua", "python", "c", "go", "rust",
          "bash", "javascript", "typescript",
          "html", "css", "json", "markdown",
        },
        sync_install  = false,
        auto_install  = true,
        highlight     = { enable = true, additional_vim_regex_highlighting = false },
        indent        = { enable = true },
      })
    end,
  },

  -- LSP
  { "neovim/nvim-lspconfig" },
  {
    "williamboman/mason.nvim",
    config = function()
      require("mason").setup()
    end,
  },
  {
    "williamboman/mason-lspconfig.nvim",
    dependencies = { "williamboman/mason.nvim", "neovim/nvim-lspconfig" },
    config = function()
      require("mason-lspconfig").setup({
        ensure_installed = { "lua_ls", "pyright", "clangd", "rust_analyzer", "bashls", "ts_ls" },
        automatic_installation = true,
      })
    end,
  },
  {
    "echasnovski/mini.icons",
    version = false,
    config = function()
      require("mini.icons").setup()
    end,
  },

  -- Completion
  {
    "hrsh7th/nvim-cmp",
    dependencies = {
      "hrsh7th/cmp-nvim-lsp",
      "hrsh7th/cmp-buffer",
      "hrsh7th/cmp-path",
      { "L3MON4D3/LuaSnip", version = "v2.*", build = "make install_jsregexp" },
      "saadparwaiz1/cmp_luasnip",
    },
    config = function()
      local cmp     = require("cmp")
      local luasnip = require("luasnip")
      cmp.setup({
        snippet = {
          expand = function(args) luasnip.lsp_expand(args.body) end,
        },
        window = {
          completion    = cmp.config.window.bordered(),
          documentation = cmp.config.window.bordered(),
        },
        mapping = cmp.mapping.preset.insert({
          ["<C-b>"]     = cmp.mapping.scroll_docs(-4),
          ["<C-f>"]     = cmp.mapping.scroll_docs(4),
          ["<C-Space>"] = cmp.mapping.complete(),
          ["<C-e>"]     = cmp.mapping.abort(),
          ["<CR>"]      = cmp.mapping.confirm({ select = true }),
          ["<Tab>"] = cmp.mapping(function(fallback)
            if cmp.visible() then
              cmp.select_next_item()
            elseif luasnip.expand_or_jumpable() then
              luasnip.expand_or_jump()
            else
              fallback()
            end
          end, { "i", "s" }),
          ["<S-Tab>"] = cmp.mapping(function(fallback)
            if cmp.visible() then
              cmp.select_prev_item()
            elseif luasnip.jumpable(-1) then
              luasnip.jump(-1)
            else
              fallback()
            end
          end, { "i", "s" }),
        }),
        sources = cmp.config.sources({
          { name = "nvim_lsp" },
          { name = "luasnip" },
        }, {
          { name = "buffer" },
          { name = "path" },
        }),
      })
    end,
  },

  -- Markdown rendering
  {
    "MeanderingProgrammer/render-markdown.nvim",
    dependencies = { "nvim-treesitter/nvim-treesitter", "echasnovski/mini.icons" },
    config = function()
      require("render-markdown").setup({})
    end,
  },

  -- Inline images (Kitty graphics protocol)
  {
    "3rd/image.nvim",
    build = false,
    opts = {
      backend = "kitty",
      processor = "magick_cli",
      max_width_window_percentage = 100,
      max_height_window_percentage = 90,
      integrations = {
        markdown = { enabled = true },
      },
    },
  },

  -- Dashboard
  {
    "goolord/alpha-nvim",
    lazy = false,
    config = function()
      local alpha     = require("alpha")
      local dashboard = require("alpha.themes.dashboard")
      dashboard.section.header.val = {
        "███    ██ ███████  ██████  ██    ██ ██ ███    ███",
        "████   ██ ██      ██    ██ ██    ██ ██ ████  ████",
        "██ ██  ██ █████   ██    ██ ██    ██ ██ ██ ████ ██",
        "██  ██ ██ ██      ██    ██  ██  ██  ██ ██  ██  ██",
        "██   ████ ███████  ██████    ████   ██ ██      ██",
      }
      dashboard.section.buttons.val = {
        dashboard.button("f", "  Find file",           ":Telescope find_files<CR>"),
        dashboard.button("e", "  New file",            ":ene <BAR> startinsert<CR>"),
        dashboard.button("r", "  Recently used files", ":Telescope oldfiles<CR>"),
        dashboard.button("o", "  Open Oil",            ":Oil<CR>"),
        dashboard.button("g", "  Find text",           ":Telescope live_grep<CR>"),
        dashboard.button("c", "  Configuration",       ":e ~/.config/nvim/init.lua<CR>"),
        dashboard.button("q", "  Quit Neovim",         ":qa<CR>"),
      }
      dashboard.section.footer.val = '"seek nothing outside yourself"'
      alpha.setup(dashboard.opts)
      vim.cmd("autocmd FileType alpha setlocal nofoldenable")
    end,
  },
}, {
  ui = { border = "rounded" },
})

-- Vault graph: render the Markdown link graph and open it as an image
vim.api.nvim_create_user_command("VaultGraph", function()
  local script = vim.fn.expand("~/.config/nvim/scripts/vault_graph.py")
  local output = vim.fn.stdpath("cache") .. "/vault-graph.png"
  local start = vim.api.nvim_buf_get_name(0)
  if start == "" then start = vim.fn.getcwd() end

  local result = vim.fn.system({ "python3", script, start, output })
  if vim.v.shell_error ~= 0 then
    vim.notify("Vault graph failed:\n" .. result, vim.log.levels.ERROR)
    return
  end

  vim.cmd("tabnew " .. vim.fn.fnameescape(output))
  vim.notify(vim.trim(result), vim.log.levels.INFO)
end, { desc = "Render the current Markdown vault as a link graph" })

map("n", "<leader>gv", ":VaultGraph<CR>", { desc = "Vault graph" })

-- Zoom the image currently shown by image.nvim (e.g. the :VaultGraph tab).
-- Buffer-local, so it only affects image buffers: + bigger, - smaller, 0 reset.
local function image_set_zoom(percent)
  local images = require("image").get_images({ buffer = vim.api.nvim_get_current_buf() })
  if #images == 0 then
    images = require("image").get_images({ window = vim.api.nvim_get_current_win() })
  end
  for _, img in ipairs(images) do
    img.max_width_window_percentage = 100
    img.max_height_window_percentage = percent
    img:render()
  end
end

vim.api.nvim_create_autocmd("FileType", {
  pattern = "image_nvim",
  callback = function(args)
    local buf = args.buf
    local function current_percent()
      local img = require("image").get_images({ buffer = buf })[1]
      return (img and img.max_height_window_percentage) or 90
    end
    vim.keymap.set("n", "+", function()
      image_set_zoom(math.min(100, current_percent() + 10))
    end, { buffer = buf, desc = "Zoom image in" })
    vim.keymap.set("n", "-", function()
      image_set_zoom(math.max(20, current_percent() - 10))
    end, { buffer = buf, desc = "Zoom image out" })
    vim.keymap.set("n", "0", function() image_set_zoom(90) end, { buffer = buf, desc = "Reset image zoom" })
  end,
})

-- Markdown links: resolve both the normal `[text](relative/path.md)` links and
-- Obsidian `[[vault/path|text]]` wikilinks with `gf`.
local function markdown_target_exists(path)
  return vim.fn.filereadable(path) == 1
    or vim.fn.filereadable(path .. ".md") == 1
    or vim.fn.isdirectory(path) == 1
end

local function find_vault_root(start_dir)
  local dir = start_dir
  while dir and dir ~= "" do
    if vim.fn.filereadable(dir .. "/index.md") == 1 or vim.fn.isdirectory(dir .. "/.obsidian") == 1 then
      return dir
    end
    local parent = vim.fn.fnamemodify(dir, ":h")
    if parent == dir then break end
    dir = parent
  end
  return nil
end

function _G.MarkdownInclude(fname)
  local target = fname:gsub("#.*$", "")
  if target == "" then return fname end

  local here = vim.fn.expand("%:p:h")
  local relative = vim.fn.fnamemodify(here .. "/" .. target, ":p")
  if markdown_target_exists(relative) then return target end

  local root = find_vault_root(here)
  if root then
    local from_root = root .. "/" .. target:gsub("^%./", "")
    if markdown_target_exists(from_root) then return from_root end
  end

  return target
end

vim.api.nvim_create_autocmd("FileType", {
  pattern = "markdown",
  callback = function()
    vim.opt_local.suffixesadd:append(".md")
    vim.opt_local.includeexpr = "v:lua.MarkdownInclude(v:fname)"
  end,
})

-- Digital Brain: open the vault home page from anywhere
local vault_home = vim.fn.fnamemodify(vim.fn.expand("~/Documents/DB/index.md"), ":p")

local function find_open_buffer(path)
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    if vim.api.nvim_buf_is_loaded(buf) then
      local name = vim.api.nvim_buf_get_name(buf)
      if name ~= "" and vim.fn.fnamemodify(name, ":p") == path then
        return buf
      end
    end
  end
  return nil
end

vim.api.nvim_create_user_command("DigitalBrain", function(opts)
  if vim.fn.filereadable(vault_home) == 0 then
    vim.notify("Digital Brain not found: " .. vault_home, vim.log.levels.ERROR)
    return
  end

  -- :DigitalBrain! always opens a new tab.
  if opts.bang then
    vim.cmd.tabedit(vim.fn.fnameescape(vault_home))
    return
  end

  -- If the home page is already shown, jump to that window instead of duplicating it.
  local buf = find_open_buffer(vault_home)
  if buf then
    local wins = vim.fn.win_findbuf(buf)
    if #wins > 0 then
      vim.api.nvim_set_current_win(wins[1])
      return
    end
  end

  vim.cmd.edit(vim.fn.fnameescape(vault_home))
end, { bang = true, desc = "Open the Digital Brain vault home" })

map("n", "<leader>db", ":DigitalBrain<CR>", { desc = "Digital Brain home" })

-- LSP server configuration
local capabilities = require("cmp_nvim_lsp").default_capabilities()
local servers = { "lua_ls", "pyright", "clangd", "rust_analyzer", "bashls", "ts_ls" }
for _, server in ipairs(servers) do
  vim.lsp.config(server, { capabilities = capabilities })
end
vim.lsp.enable(servers)
