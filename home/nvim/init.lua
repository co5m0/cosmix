-- Enabled vim.loader.enable() at startup. This compiles Lua to bytecode, significantly improving startup time
if vim.loader then
    vim.loader.enable()
end

-- Set <space> as the leader key
vim.g.mapleader = " "
vim.g.maplocalleader = " "

--------------------------------------------
-- General Settings
--------------------------------------------
local opt = vim.opt

opt.number = true
opt.cursorcolumn = true
opt.completeopt = "menuone,noselect"
opt.history = 500
opt.breakindent = true
opt.undofile = true
opt.signcolumn = "yes"
opt.updatetime = 250
opt.timeoutlen = 300
opt.inccommand = "split"
opt.splitright = true
opt.splitbelow = true
opt.scrolloff = 7
opt.ignorecase = true
opt.smartcase = true
opt.showmatch = true
opt.matchtime = 2
opt.termguicolors = true

-- Folding
opt.foldcolumn = "0"
opt.foldlevel = 99
opt.foldlevelstart = 10
opt.foldenable = true
opt.foldmethod = "expr"
opt.foldexpr = "v:lua.vim.treesitter.foldexpr()"

-- Search
opt.hlsearch = true

-- Swap
opt.swapfile = false

-- Tabs & Indent
opt.expandtab = true
opt.shiftwidth = 4
opt.tabstop = 4
opt.smartindent = true
opt.wrap = true
opt.linebreak = true

--------------------------------------------
-- Keymaps
--------------------------------------------
local map = vim.keymap.set

-- Save with Ctrl + s
map("n", "<C-s>", ":w<CR>", { silent = true, desc = "Save file" })
-- Sudo write (W)
vim.api.nvim_create_user_command("W", "lua require'utils'.sudo_write()", {})

-- Better movement in wrapped lines
map("n", "k", "v:count == 0 ? 'gk' : 'k'", { expr = true, silent = true })
map("n", "j", "v:count == 0 ? 'gj' : 'j'", { expr = true, silent = true })

-- Move lines up/down (The Primeagen style)
map("v", "J", ":m '>+1<CR>gv=gv", { desc = "Move line down" })
map("v", "K", ":m '<-2<CR>gv=gv", { desc = "Move line up" })

-- Clear search highlight
map("n", "<Esc>", "<cmd>nohlsearch<CR>")

-- Resize windows
map("n", "<Up>", "<cmd>resize +2<cr>", { desc = "Resize window height +" })
map("n", "<Down>", "<cmd>resize -2<cr>", { desc = "Resize window height -" })
map("n", "<Left>", "<cmd>vertical resize -2<cr>", { desc = "Resize window width -" })
map("n", "<Right>", "<cmd>vertical resize +2<cr>", { desc = "Resize window width +" })

-- Window navigation
map("n", "<C-h>", "<C-w>h", { desc = "Move to left window" })
map("n", "<C-j>", "<C-w>j", { desc = "Move to lower window" })
map("n", "<C-k>", "<C-w>k", { desc = "Move to upper window" })
map("n", "<C-l>", "<C-w>l", { desc = "Move to right window" })

-- Terminal
-- Open a terminal in a horizontal split (opens below; splitbelow is set)
map("n", "<leader>tx", "<cmd>split | terminal<cr>", { desc = "Open [T]erminal (split)" })
-- Open a terminal in a new tab
map("n", "<leader>tt", "<cmd>tabnew | terminal<cr>", { desc = "Open [T]erminal (split)" })
-- Open a terminal in a vertical split (opens right; splitright is set)
map("n", "<leader>tv", "<cmd>vsplit | terminal<cr>", { desc = "Open [T]erminal ([V]split)" })
-- Exit terminal-mode (leaves Esc fully available to TUI apps in the terminal)
map("t", "<C-;>", "<C-\\><C-n>", { desc = "Exit terminal mode" })
-- Window navigation from terminal mode (mirrors the normal-mode <C-hjkl> maps)
map("t", "<C-h>", "<C-\\><C-n><C-w>h", { desc = "Move to left window" })
map("t", "<C-j>", "<C-\\><C-n><C-w>j", { desc = "Move to lower window" })
map("t", "<C-k>", "<C-\\><C-n><C-w>k", { desc = "Move to upper window" })
map("t", "<C-l>", "<C-\\><C-n><C-w>l", { desc = "Move to right window" })

-- Diagnostic keymaps (Using Trouble primarily now, but these are decent fallbacks)
map("n", "[d", vim.diagnostic.goto_prev, { desc = "Go to previous [D]iagnostic message" })
map("n", "]d", vim.diagnostic.goto_next, { desc = "Go to next [D]iagnostic message" })
map("n", "<leader>e", vim.diagnostic.open_float, { desc = "Show diagnostic [E]rror messages" })

-- Search selected text (Lua replacement for the old Vimscript function)
map("x", "//", function()
    vim.cmd('noau normal! "vy"')
    local text = vim.fn.getreg("v")
    vim.fn.setreg("v", {})
    text = string.gsub(text, "\n", "")
    -- Escape magic chars for regex search
    text = string.gsub(text, "[%[%)%^%$%.%*%+%?%%]", "%%%1")
    vim.fn.setreg("/", text)
    vim.cmd("set hlsearch")
end, { desc = "Search selected text" })

--------------------------------------------
-- Autocommands
--------------------------------------------
local augroup = vim.api.nvim_create_augroup
local autocmd = vim.api.nvim_create_autocmd

-- Highlight on yank
autocmd("TextYankPost", {
    group = augroup("YankHighlight", { clear = true }),
    callback = function()
        vim.highlight.on_yank()
    end,
})

-- Terminal buffers: hide gutter chrome and start in insert mode
local term_settings = augroup("TermSettings", { clear = true })
-- last-output timestamp per terminal buffer, read by the agent picker
local terminal_activity = {}
autocmd("TermOpen", {
    group = term_settings,
    callback = function()
        vim.opt_local.number = false
        vim.opt_local.relativenumber = false
        vim.opt_local.signcolumn = "no"
        vim.opt_local.cursorcolumn = false -- global cursorcolumn is on
        vim.cmd("startinsert")
        vim.api.nvim_buf_attach(vim.api.nvim_get_current_buf(), false, {
            on_lines = function(_, b)
                terminal_activity[b] = (vim.uv or vim.loop).now()
            end,
        })
    end,
})

-- Called over RPC by `agents pick`: focus the terminal whose job is an ancestor of pid
function _G.agent_focus(pid)
    local terms = {}
    for _, b in ipairs(vim.api.nvim_list_bufs()) do
        if vim.bo[b].buftype == "terminal" and vim.b[b].terminal_job_pid then
            terms[vim.b[b].terminal_job_pid] = b
        end
    end
    while pid and pid > 1 and not terms[pid] do
        local proc = vim.api.nvim_get_proc(pid)
        pid = proc and proc.ppid
    end
    local buf = pid and terms[pid]
    if not buf then
        return 0
    end
    local win = vim.fn.win_findbuf(buf)[1]
    if win then
        vim.api.nvim_set_current_win(win)
    else
        vim.api.nvim_set_current_buf(buf)
    end
    vim.cmd("startinsert")
    return 1
end

-- The tabline is not redrawn when b:term_title changes
autocmd({ "TermLeave", "TextChangedT", "BufEnter" }, {
    group = term_settings,
    callback = function()
        vim.schedule(function()
            vim.cmd.redrawtabline()
        end)
    end,
})

-- Auto-save/Read check
autocmd({ "FocusGained", "BufEnter" }, {
    pattern = "*",
    command = "checktime",
})

-- Restore cursor position
autocmd("BufReadPost", {
    callback = function(args)
        local mark = vim.api.nvim_buf_get_mark(args.buf, '"')
        local line_count = vim.api.nvim_buf_line_count(args.buf)
        if mark[1] > 0 and mark[1] <= line_count then
            pcall(vim.api.nvim_win_set_cursor, 0, mark)
        end
    end,
})

-- Filetypes
vim.filetype.add({
    extension = {
        tf = "terraform",
        tfvars = "terraform",
        tfstate = "json",
        yaml = "yaml",
        yml = "yaml",
    },
})

--------------------------------------------
-- Lazy Plugin Manager
--------------------------------------------
local function get_root()
    return vim.fs.root(0, ".git") or vim.uv.cwd()
end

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

require("lazy").setup({
    -- Libraries
    "nvim-lua/plenary.nvim",
    "nvim-tree/nvim-web-devicons",
    "MunifTanjim/nui.nvim",

    -- Theme
    {
        "catppuccin/nvim",
        name = "catppuccin",
        priority = 1000,
        config = function()
            vim.cmd.colorscheme("catppuccin")
        end,
    },

    -- Better Lua Development (Replaces deprecated neodev)
    {
        "folke/lazydev.nvim",
        ft = "lua", -- only load on lua files
        opts = {
            library = {
                { path = "luvit-meta/library", words = { "vim%.uv" } },
            },
        },
    },
    { "Bilal2453/luvit-meta",  lazy = true },

    -- UI: Noice (Modern Notifications)
    {
        "folke/noice.nvim",
        event = "VeryLazy",
        dependencies = {
            "rcarriga/nvim-notify",
        },
        opts = {
            lsp = {
                override = {
                    ["vim.lsp.util.convert_input_to_markdown_lines"] = true,
                    ["vim.lsp.util.stylize_markdown"] = true,
                    ["cmp.entry.get_documentation"] = true,
                },
            },
            presets = {
                bottom_search = true,
                command_palette = true,
                long_message_to_split = true,
                inc_rename = false,
                lsp_doc_border = false,
            },
        },
    },

    -- Utilities (Mini.nvim replaces comment.nvim, autopairs, surround)
    {
        "echasnovski/mini.nvim",
        version = "*",
        config = function()
            require("mini.surround").setup({
                mappings = {
                    add = "gza",            -- Add surrounding in Normal and Visual modes
                    delete = "gzd",         -- Delete surrounding
                    find = "gzf",           -- Find surrounding (to the right)
                    find_left = "gzF",      -- Find surrounding (to the left)
                    highlight = "gzh",      -- Highlight surrounding
                    replace = "gzr",        -- Replace surrounding
                    update_n_lines = "gzn", -- Update `n_lines`
                },
            })
            require("mini.pairs").setup()
            -- Native commenting (gc) is available in Neovim 0.10+
        end,
    },

    -- UI: Lualine
    {
        "nvim-lualine/lualine.nvim",
        opts = {
            options = {
                theme = "palenight",
                globalstatus = true,
                component_separators = "|",
                section_separators = "",
            },
            sections = {
                lualine_c = { { "filename", path = 1 } }, -- Relative path
            },
        },
    },

    -- UI: Indent Guides
    {
        "lukas-reineke/indent-blankline.nvim",
        main = "ibl",
        opts = {},
    },

    -- UI: Tabline (Kept per preference)
    {
        "crispgm/nvim-tabline",
        config = function()
            require("tabline").setup({
                show_index = true,
                show_modify = true,
                show_icon = false,
                modify_indicator = "+",
                no_name = "No name",
                fnamemodify = function(bufname)
                    if bufname:match("^term://") then
                        local title = vim.b[vim.fn.bufnr(bufname)].term_title
                        if title and title ~= "" and not title:match("^term://") then
                            return title
                        end
                    end
                    return vim.fn.fnamemodify(bufname, ":t")
                end,
            })
        end,
    },

    -- File Explorer: Neo-tree
    {
        "nvim-neo-tree/neo-tree.nvim",
        branch = "v3.x",
        dependencies = {
            "nvim-lua/plenary.nvim",
            "nvim-tree/nvim-web-devicons",
            "MunifTanjim/nui.nvim",
        },
        config = function()
            require("neo-tree").setup({
                sync_root_with_cwd = true,
                respect_buf_cwd = true,
                update_focused_file = {
                    enable = true,
                    update_root = true
                },
                close_if_last_window = true,
                filesystem = {
                    filtered_items = {
                        visible = true,
                        hide_dotfiles = false,
                        hide_gitignored = false,
                    },
                    follow_current_file = {
                        enabled = true,
                    },
                },
                window = {
                    mappings = {
                        ["v"] = "open_vsplit",
                        ["x"] = "open_split",
                        ["s"] = "none",
                        ["S"] = "none",
                    },
                },
            })

            vim.keymap.set("n", "\\", function()
                vim.cmd("Neotree reveal dir=" .. get_root())
            end, { desc = "Reveal file in Neo-tree (Root)" })

            vim.keymap.set("n", "-", function()
                vim.cmd("Neotree toggle dir=" .. get_root())
            end, { desc = "Toggle Neo-tree (Root)" })
        end,
    },

    -- Git: Gitsigns (Gutter & Blame)
    {
        "lewis6991/gitsigns.nvim",
        opts = {
            signs = {
                add = { text = "+" },
                change = { text = "~" },
                delete = { text = "_" },
                topdelete = { text = "‾" },
                changedelete = { text = "~" },
            },
            on_attach = function(bufnr)
                local gs = package.loaded.gitsigns
                local function map(mode, l, r, opts)
                    opts = opts or {}
                    opts.buffer = bufnr
                    vim.keymap.set(mode, l, r, opts)
                end
                -- Actions
                map("n", "]c", function()
                    if vim.wo.diff then
                        return "]c"
                    end
                    vim.schedule(function()
                        gs.nav_hunk()
                    end)
                    return "<Ignore>"
                end, { expr = true, desc = "Next Hunk" })
                map("n", "[c", function()
                    if vim.wo.diff then
                        return "[c"
                    end
                    vim.schedule(function()
                        gs.prev_hunk()
                    end)
                    return "<Ignore>"
                end, { expr = true, desc = "Prev Hunk" })
                map("n", "<leader>hs", gs.stage_hunk, { desc = "Stage Hunk" })
                map("n", "<leader>hr", gs.reset_hunk, { desc = "Reset Hunk" })
                map("n", "<leader>hp", gs.preview_hunk, { desc = "Preview Hunk" })
                map("n", "<leader>tb", gs.toggle_current_line_blame, { desc = "Toggle Line Blame" })
                map("n", "<leader>hd", gs.diffthis, { desc = "Diff This" })
            end,
        },
    },

    -- Git
    { "kdheepak/lazygit.nvim", cmd = "LazyGit" },

    -- Telescope
    {
        "nvim-telescope/telescope.nvim",
        dependencies = {
            { "nvim-telescope/telescope-fzf-native.nvim", build = "make" },
        },
        config = function()
            local telescope = require("telescope")
            local builtin = require("telescope.builtin")

            telescope.setup({
                defaults = {
                    mappings = { i = { ["<esc>"] = require("telescope.actions").close } },
                },
            })
            pcall(telescope.load_extension, "fzf")

            -- Agent terminals picker
            local agent_clis = { claude = true, codex = true, antigravity = true, pi = true }
            vim.api.nvim_set_hl(0, "AgentBusy", { fg = "#61afef", default = true })
            vim.api.nvim_set_hl(0, "AgentIdle", { fg = "#98c379", default = true })
            vim.api.nvim_set_hl(0, "AgentInput", { fg = "#e5c07b", default = true })

            local function find_agent(pid)
                local proc = vim.api.nvim_get_proc(pid)
                if proc then
                    -- nix wraps binaries: claude runs as .claude-wrapped
                    local name = proc.name:gsub("^%.", ""):gsub("%-wrapped$", "")
                    if agent_clis[name] then
                        return name, pid
                    end
                end
                for _, child in ipairs(vim.api.nvim_get_proc_children(pid)) do
                    local nested, nested_pid = find_agent(child)
                    if nested then
                        return nested, nested_pid
                    end
                end
            end

            local function agent_picker()
                -- status written by `agents hook`; agents without hooks fall back to output activity
                local states = {}
                for _, f in ipairs(vim.fn.glob((vim.env.XDG_RUNTIME_DIR or "/tmp") .. "/agents/*", false, true)) do
                    local fields = vim.split(vim.fn.readfile(f)[1] or "", "\31")
                    if fields[3] then
                        states[tonumber(fields[3])] = fields[1]
                    end
                end
                local entries = {}
                for _, buf in ipairs(vim.api.nvim_list_bufs()) do
                    if vim.bo[buf].buftype == "terminal" then
                        local pid = vim.b[buf].terminal_job_pid
                        local agent, agent_pid
                        if pid then
                            agent, agent_pid = find_agent(pid)
                        end
                        if agent then
                            -- ponytail: status is a snapshot at picker open; reopen to refresh
                            local now = (vim.uv or vim.loop).now()
                            local active = now - (terminal_activity[buf] or 0) < 2000
                            table.insert(entries, {
                                bufnr = buf,
                                state = states[agent_pid] or (active and "busy" or "idle"),
                                display = string.format("%s: %s", agent, vim.b[buf].term_title or ""),
                            })
                        end
                    end
                end
                require("telescope.pickers")
                    .new({}, {
                        prompt_title = "Agents",
                        finder = require("telescope.finders").new_table({
                            results = entries,
                            entry_maker = function(e)
                                return {
                                    value = e,
                                    ordinal = e.display,
                                    display = function()
                                        local hl = e.state == "busy" and "AgentBusy"
                                            or e.state == "input" and "AgentInput"
                                            or "AgentIdle"
                                        return "● " .. e.display, { { { 0, #"●" }, hl } }
                                    end,
                                }
                            end,
                        }),
                        sorter = require("telescope.config").values.generic_sorter({}),
                        previewer = require("telescope.previewers").new_buffer_previewer({
                            title = "Conversation",
                            define_preview = function(self, entry)
                                local lines = vim.api.nvim_buf_get_lines(entry.value.bufnr, 0, -1, false)
                                while #lines > 0 and lines[#lines] == "" do
                                    table.remove(lines)
                                end
                                vim.api.nvim_buf_set_lines(self.state.bufnr, 0, -1, false, lines)
                                local win = self.state.winid
                                vim.schedule(function()
                                    if vim.api.nvim_win_is_valid(win) then
                                        vim.api.nvim_win_set_cursor(win, { math.max(#lines, 1), 0 })
                                    end
                                end)
                            end,
                        }),
                        attach_mappings = function(prompt_bufnr)
                            require("telescope.actions").select_default:replace(function()
                                local entry = require("telescope.actions.state").get_selected_entry()
                                require("telescope.actions").close(prompt_bufnr)
                                local win = vim.fn.win_findbuf(entry.value.bufnr)[1]
                                if win then
                                    vim.api.nvim_set_current_win(win)
                                else
                                    vim.api.nvim_set_current_buf(entry.value.bufnr)
                                end
                                vim.cmd("startinsert")
                            end)
                            return true
                        end,
                    })
                    :find()
            end

            -- Keymaps
            vim.keymap.set("n", "<leader>ta", agent_picker, { desc = "[T]erminal [A]gents" })
            vim.keymap.set("n", "<leader>?", builtin.oldfiles, { desc = "[?] Find recently opened files" })
            vim.keymap.set("n", "<leader>p", builtin.find_files, { desc = "Search Git Files" })
            vim.keymap.set("n", "<C-p>", builtin.git_files, { desc = "Search Files" })
            vim.keymap.set("v", "<C-f>", function()
                local text = vim.getVisualSelection()
                builtin.current_buffer_fuzzy_find({ default_text = text })
            end)
            vim.keymap.set("n", "<C-o>", builtin.buffers, { desc = "Open Buffers" })
            vim.keymap.set("n", "<C-F>", function()
                builtin.live_grep({ cwd = get_root() })
            end, { desc = "[S]earch Files (Root)" })

            vim.keymap.set("n", "<leader>sg", builtin.live_grep, { desc = "[S]earch by [G]rep" })
            vim.keymap.set("n", "<leader>sd", builtin.diagnostics, { desc = "[S]earch [D]iagnostics" })
        end,
    },

    -- UI: Trouble (Better Diagnostics)
    {
        "folke/trouble.nvim",
        dependencies = { "nvim-tree/nvim-web-devicons" },
        opts = {},
        cmd = "Trouble",
        keys = {
            { "<leader>xx", "<cmd>Trouble diagnostics toggle<cr>",              desc = "Diagnostics (Trouble)" },
            { "<leader>xX", "<cmd>Trouble diagnostics toggle filter.buf=0<cr>", desc = "Buffer Diagnostics (Trouble)" },
            { "<leader>cs", "<cmd>Trouble symbols toggle focus=false<cr>",      desc = "Symbols (Trouble)" },
            {
                "<leader>cl",
                "<cmd>Trouble lsp toggle focus=false win.position=right<cr>",
                desc = "LSP Definitions / references / ... (Trouble)",
            },
            { "<leader>xL", "<cmd>Trouble loclist toggle<cr>", desc = "Location List (Trouble)" },
            { "<leader>xQ", "<cmd>Trouble qflist toggle<cr>",  desc = "Quickfix List (Trouble)" },
        },
    },

    -- -- Treesitter
    -- {
    --     "nvim-treesitter/nvim-treesitter",
    --     build = ":TSUpdate",
    --     config = function()
    --         require("nvim-treesitter.configs").setup({
    --             ensure_installed = {
    --                 "c",
    --                 "cpp",
    --                 "go",
    --                 "lua",
    --                 "python",
    --                 "rust",
    --                 "tsx",
    --                 "javascript",
    --                 "typescript",
    --                 "vim",
    --                 "vimdoc",
    --                 "terraform",
    --                 "hcl",
    --                 "json",
    --                 "yaml",
    --             },
    --             auto_install = true,
    --             highlight = { enable = true },
    --             indent = { enable = true },
    --             textobjects = {
    --                 select = {
    --                     enable = true,
    --                     lookahead = true,
    --                     keymaps = {
    --                         ["aa"] = "@parameter.outer",
    --                         ["ia"] = "@parameter.inner",
    --                         ["af"] = "@function.outer",
    --                         ["if"] = "@function.inner",
    --                     },
    --                 },
    --             },
    --         })
    --     end,
    -- },

    -- Formatting (Conform)
    {
        "stevearc/conform.nvim",
        event = { "BufWritePre" },
        opts = function()
            -- Locate a project-local prettier.cjs by walking up from the file's
            -- directory, and run it through `node`. Some yarn-workspace installs
            -- ship prettier.cjs without the executable bit, which makes conform's
            -- executable() check fail and silently skip prettier on save.
            local function prettier_cjs(dirname)
                local dir = dirname
                while dir and dir ~= "" do
                    local cjs = dir .. "/node_modules/prettier/bin/prettier.cjs"
                    if (vim.uv or vim.loop).fs_stat(cjs) then
                        return cjs
                    end
                    local parent = vim.fs.dirname(dir)
                    if parent == dir then
                        break
                    end
                    dir = parent
                end
            end
            return {
                formatters = {
                    prettier = {
                        command = function(_, ctx)
                            return prettier_cjs(ctx.dirname) and "node" or "prettier"
                        end,
                        args = function(_, ctx)
                            local prettier_args = { "--stdin-filepath", "$FILENAME" }
                            local cjs = prettier_cjs(ctx.dirname)
                            if cjs then
                                table.insert(prettier_args, 1, cjs)
                            end
                            return prettier_args
                        end,
                    },
                    jq = { args = { "--indent", "2" } },
                    biome = { prefer_local = "node_modules/.bin" },
                    oxfmt = {
                        command = "oxfmt",
                        args = { "--stdin-filepath", "$FILENAME", "-" },
                        stdin = true,
                        prefer_local = "node_modules/.bin",
                    },
                },
                formatters_by_ft = {
                    lua = { "stylua" },
                    python = { "isort", "black" },
                    javascript = { "biome", "oxfmt", "prettier", stop_after_first = true },
                    javascriptreact = { "biome", "oxfmt", "prettier", stop_after_first = true },
                    typescript = { "biome", "oxfmt", "prettier", stop_after_first = true },
                    typescriptreact = { "biome", "oxfmt", "prettier", stop_after_first = true },
                    terraform = { "terraform_fmt" },
                    json = { "jq" },
                    yaml = { "prettier" },
                },
                format_on_save = { timeout_ms = 500, lsp_fallback = true },
            }
        end,
    },

    -- LSP Configuration
    {
        "neovim/nvim-lspconfig",
        dependencies = {
            { "j-hui/fidget.nvim", opts = {} },
            "hrsh7th/cmp-nvim-lsp",
        },
        config = function()
            local capabilities = vim.lsp.protocol.make_client_capabilities()
            capabilities = vim.tbl_deep_extend("force", capabilities, require("cmp_nvim_lsp").default_capabilities())

            -- Define servers and settings
            -- NOTE: Ensure these servers are installed via Nix/system!
            local servers = {
                terraformls = {},
                tflint = {},
                gopls = {},
                tsgo = {
                    cmd = { "tsc", "--lsp", "--stdio" },
                    settings = {
                        typescript = {
                            inlayHints = {
                                parameterNames = { enabled = "all" },
                            },
                            preferences = {
                                includeCompletionsForModuleExports = true,
                                quoteStyle = "auto",
                            },
                        },
                    },
                },
                rust_analyzer = {},
                zls = {},
                lua_ls = {
                    settings = {
                        Lua = {
                            completion = { callSnippet = "Replace" },
                        },
                    },
                },
                nil_ls = {},
                nixd = {
                    cmd = { "nixd" },
                    settings = {
                        nixd = {
                            nixpkgs = {
                                expr = "import <nixpkgs> { }",
                            },
                            formatting = {
                                command = { "nixfmt" },
                            },
                            options = {
                                nixos = {
                                    expr =
                                    '(builtins.getFlake ("git+file://" + toString ./.)).nixosConfigurations.k-on.options',
                                },
                                home_manager = {
                                    expr =
                                    '(builtins.getFlake ("git+file://" + toString ./.)).homeConfigurations."ruixi@k-on".options',
                                },
                            },
                        },
                    },
                },
                yamlls = {
                    settings = {
                        yaml = {
                            schemaStore = { enable = true, url = "https://www.schemastore.org/api/json/catalog.json" },
                        },
                    },
                },
            }

            for server_name, config in pairs(servers) do
                config.capabilities = vim.tbl_deep_extend("force", {}, capabilities, config.capabilities or {})
                vim.lsp.config[server_name] = config
                vim.lsp.enable(server_name)
            end

            -- LSP Attach Auto-Config
            vim.api.nvim_create_autocmd("LspAttach", {
                group = vim.api.nvim_create_augroup("kickstart-lsp-attach", { clear = true }),
                callback = function(event)
                    local map = function(keys, func, desc)
                        vim.keymap.set("n", keys, func, { buffer = event.buf, desc = "LSP: " .. desc })
                    end
                    map("gd", require("telescope.builtin").lsp_definitions, "[G]oto [D]efinition")
                    map("gr", require("telescope.builtin").lsp_references, "[G]oto [R]eferences")
                    map("gI", require("telescope.builtin").lsp_implementations, "[G]oto [I]mplementation")
                    map("K", vim.lsp.buf.hover, "Hover Documentation")
                    map("<leader>rn", vim.lsp.buf.rename, "[R]e[n]ame")
                    map("<leader>ca", vim.lsp.buf.code_action, "[C]ode [A]ction")
                    map("<leader>ds", require("telescope.builtin").lsp_document_symbols, "[D]ocument [S]ymbols")
                    -- Toggle Inlay Hints (0.10+)
                    if vim.lsp.inlay_hint then
                        map("<leader>th", function()
                            vim.lsp.inlay_hint.enable(not vim.lsp.inlay_hint.is_enabled())
                        end, "[T]oggle Inlay [H]ints")
                    end
                end,
            })
        end,
    },

    -- Completion
    {
        "hrsh7th/nvim-cmp",
        event = "InsertEnter",
        dependencies = {
            "hrsh7th/cmp-nvim-lsp",
            "hrsh7th/cmp-path",
            "L3MON4D3/LuaSnip",
            "saadparwaiz1/cmp_luasnip",
            "rafamadriz/friendly-snippets",
        },
        config = function()
            local cmp = require("cmp")
            local luasnip = require("luasnip")
            require("luasnip.loaders.from_vscode").lazy_load()
            luasnip.config.setup({})

            cmp.setup({
                snippet = {
                    expand = function(args)
                        luasnip.lsp_expand(args.body)
                    end,
                },
                completion = { completeopt = "menu,menuone,noinsert" },
                mapping = cmp.mapping.preset.insert({
                    ["<C-n>"] = cmp.mapping.select_next_item(),
                    ["<C-p>"] = cmp.mapping.select_prev_item(),
                    ["<C-y>"] = cmp.mapping.confirm({ select = true }),
                    ["<C-Space>"] = cmp.mapping.complete(),
                    ["<C-l>"] = cmp.mapping(function()
                        if luasnip.expand_or_locally_jumpable() then
                            luasnip.expand_or_jump()
                        end
                    end, { "i", "s" }),
                    ["<C-h>"] = cmp.mapping(function()
                        if luasnip.locally_jumpable(-1) then
                            luasnip.jump(-1)
                        end
                    end, { "i", "s" }),
                }),
                sources = {
                    { name = "nvim_lsp" },
                    { name = "luasnip" },
                    { name = "path" },
                },
            })
        end,
    },

    -- Neogit
    {
        "NeogitOrg/neogit",
        lazy = true,
        dependencies = {
            -- Only one of these is needed.
            "sindrets/diffview.nvim", -- optional
            -- "esmuellert/codediff.nvim", -- optional

            -- For a custom log pager
            "m00qek/baleia.nvim", -- optional

            -- Only one of these is needed.
            "nvim-telescope/telescope.nvim", -- optional
            -- "ibhagwan/fzf-lua",      -- optional
            -- "nvim-mini/mini.pick",   -- optional
            -- "folke/snacks.nvim",     -- optional
        },
        cmd = "Neogit",
        keys = {
            { "<leader>gg", "<cmd>Neogit<cr>", desc = "Show Neogit UI" }
        }
    },

    -- Sessions
    {
        "folke/persistence.nvim",
        event = "BufReadPre",
        opts = {},
        keys = {
            { "<leader>qs", function() require("persistence").load() end,                desc = "Restore Session (cwd)" },
            { "<leader>qS", function() require("persistence").select() end,              desc = "Select Session" },
            { "<leader>ql", function() require("persistence").load({ last = true }) end, desc = "Restore Last Session" },
            { "<leader>qd", function() require("persistence").stop() end,                desc = "Don't Save Current Session" },
        },
    },
})
