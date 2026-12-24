--choco install fdpre requisites
--https://github.com/sharkdp/fd
--ripgrep
-- on windows choco install mingw on linux just need a c compiler and make I suppose

-- Leader must be set before any <leader> mapping is defined
vim.g.mapleader = ","

-- Basic Settings
vim.opt.showmatch = true               -- Show matching brackets
vim.opt.mouse = "a"                    -- Enable mouse support
vim.opt.tabstop = 4                    -- Number of columns occupied by a tab
vim.opt.softtabstop = 4                -- Number of spaces in tab when editing
vim.opt.expandtab = true               -- Convert tabs to spaces
vim.opt.shiftwidth = 4                 -- Width for autoindents
vim.opt.number = true                  -- Show line numbers
vim.opt.relativenumber = true          -- Show line numbers relative to the cursor
vim.opt.wildmode = {"longest", "list"} -- Bash-like tab completions
vim.opt.colorcolumn = "120"            -- Set a 120 column border
vim.opt.signcolumn = "yes"             -- allow space for thing
--vim.opt.cursorline = true              -- Highlight current line
vim.opt.clipboard = "unnamedplus"      -- Use system clipboard
-- Plain ssh (no tmux, no display): nvim won't auto-enable OSC 52 when 'clipboard' is set
if vim.env.SSH_TTY and not vim.env.TMUX and not vim.env.DISPLAY and not vim.env.WAYLAND_DISPLAY then
    local osc52 = require("vim.ui.clipboard.osc52")
    -- Paste from nvim's own register: reading the local clipboard can prompt or hang
    local function paste()
        return { vim.fn.getreg('"', 1, true), vim.fn.getregtype('"') }
    end
    vim.g.clipboard = {
        name = "OSC 52 (copy only)",
        copy = { ["+"] = osc52.copy("+"), ["*"] = osc52.copy("*") },
        paste = { ["+"] = paste, ["*"] = paste },
    }
end
vim.opt.wrap = false

-- Optional Settings (Uncomment if needed)
-- vim.opt.spell = true                  -- Enable spell check
vim.opt.swapfile = false              -- Disable creating swap files
vim.opt.backupdir = vim.fn.expand("~/.cache/vim") -- Directory for backup files

--opens vsp to the right
vim.opt.splitright = true

vim.g.have_nerd_font = false

-- Case-insensitive searching UNLESS \C or one or more capital letters in the search term
vim.opt.ignorecase = true
vim.opt.smartcase = true


vim.keymap.set('n', 'q', ':q!<CR>', { noremap = true, silent = true })
-- Sets how neovim will display certain whitespace characters in the editor.
--  See `:help 'list'`
--  and `:help 'listchars'`
vim.opt.list = true
vim.opt.listchars = { tab = '» ', trail = '·', nbsp = '␣' }



-- Clear highlights on search when pressing <Esc> in normal mode
--  See `:help hlsearch`
vim.keymap.set('n', '<Esc>', '<cmd>nohlsearch<CR>')

-- default colorscheme with colored keywords and types -> colors/default-plus.lua
vim.cmd.colorscheme("default-plus")

-- REMAPS --
-- open netrw
vim.keymap.set("n", "<leader>pv", vim.cmd.Ex, { desc = 'Open netrw' })

-- yiw / diw / viw also take a full ticket id like DEVSIX-10394 -> lua/ticket-textobject.lua
require('ticket-textobject')

-- ============================== PLUGINS =============================
-- Managed by the built-in vim.pack; versions are pinned in nvim-pack-lock.json
-- Update with :lua vim.pack.update()

-- Rebuild the treesitter parsers whenever nvim-treesitter is updated.
-- Must be defined before vim.pack.add() so it also fires on the first install.
vim.api.nvim_create_autocmd('PackChanged', {
    group = vim.api.nvim_create_augroup('custom-pack-changed', { clear = true }),
    callback = function(ev)
        local name, kind = ev.data.spec.name, ev.data.kind
        if name == 'nvim-treesitter' and kind == 'update' then
            if not ev.data.active then
                vim.cmd.packadd('nvim-treesitter')
            end
            vim.cmd('TSUpdate')
        end
    end,
})

vim.pack.add({
    'https://github.com/nvim-mini/mini.pick',
    'https://github.com/nvim-mini/mini.clue',
    'https://github.com/mason-org/mason.nvim',
    'https://github.com/neovim/nvim-lspconfig',
    { src = 'https://github.com/nvim-treesitter/nvim-treesitter', version = 'main' },
})

-- LSP, code completion and treesitter highlighting -> lua/languages.lua
require('languages')

-- mini.pick config this is the thing for fuzzy finding (uses rg / fd when available)
local pick = require('mini.pick')
pick.setup({
    source = {
        -- the fallback file/directory icons are nerd font glyphs, so only show them when one is available
        show = function(buf_id, items, query)
            pick.default_show(buf_id, items, query, { show_icons = vim.g.have_nerd_font })
        end,
    },
    -- full width window at the bottom of the screen, like telescope's ivy theme
    window = {
        config = function()
            local height = math.floor(0.4 * vim.o.lines)
            return {
                anchor = 'NW',
                row = vim.o.lines - height,
                col = 0,
                width = vim.o.columns,
                height = height,
            }
        end,
    },
})
vim.keymap.set('n', '<leader>ff', pick.builtin.files, { desc = 'Pick find files' })
vim.keymap.set('n', '<leader>fg', pick.builtin.grep_live, { desc = 'Pick live grep' })
vim.keymap.set('n', '<leader>fb', pick.builtin.buffers, { desc = 'Pick buffers' })
vim.keymap.set('n', '<leader>fh', pick.builtin.help, { desc = 'Pick help tags' })
-- pick a file from `git status` (modified, staged, untracked), shows the status letters
vim.keymap.set('n', '<leader>fs', function()
    local root = vim.fs.root(0, '.git') or vim.fn.getcwd()
    pick.builtin.cli({
        command = { 'git', '-c', 'core.quotePath=false', 'status', '--porcelain', '--untracked-files=all' },
        postprocess = function(lines)
            local items = {}
            for _, line in ipairs(lines) do
                if line ~= '' then
                    -- renames look like "R  old -> new", we want the new path
                    local path = line:sub(4):gsub('^.* %-> ', '')
                    table.insert(items, { text = line, path = root .. '/' .. path })
                end
            end
            return items
        end,
    }, { source = { name = 'Git status', cwd = root } })
end, { desc = 'Pick git status files' })

-- mini.clue shows a popup with the available keys after pressing a trigger key (like <leader>)
local clue = require('mini.clue')
clue.setup({
    triggers = {
        { mode = 'n', keys = '<Leader>' },
        { mode = 'x', keys = '<Leader>' },
        { mode = 'n', keys = 'g' },
        { mode = 'x', keys = 'g' },
        { mode = 'n', keys = "'" },
        { mode = 'n', keys = '`' },
        { mode = 'x', keys = "'" },
        { mode = 'x', keys = '`' },
        { mode = 'n', keys = '"' },
        { mode = 'x', keys = '"' },
        { mode = 'i', keys = '<C-r>' },
        { mode = 'c', keys = '<C-r>' },
        { mode = 'n', keys = '<C-w>' },
        { mode = 'n', keys = 'z' },
        { mode = 'x', keys = 'z' },
        { mode = 'n', keys = '[' },
        { mode = 'n', keys = ']' },
        { mode = 'i', keys = '<C-x>' },
    },
    clues = {
        { mode = 'n', keys = '<Leader>f', desc = '+Find' },
        { mode = 'n', keys = '<Leader>t', desc = '+Terminal' },
        clue.gen_clues.builtin_completion(),
        clue.gen_clues.g(),
        clue.gen_clues.marks(),
        clue.gen_clues.registers(),
        clue.gen_clues.windows(),
        clue.gen_clues.z(),
        clue.gen_clues.square_brackets(),
    },
    window = { delay = 300 },
})

-- ============================== TERMINAL CONFIG =============================
-- exit terminal
vim.api.nvim_set_keymap('t', '<leader>te', [[<C-\><C-n>]], { noremap = true, silent = true })
vim.api.nvim_create_autocmd('TermOpen', {
    group = vim.api.nvim_create_augroup('custom-rem-open',{clear =true}),
    callback = function()
        -- only for the terminal window, not for every window opened afterwards
        vim.opt_local.number = false
        vim.opt_local.relativenumber = false
        vim.cmd.startinsert()
    end
})
-- start typing right away when moving into a terminal window
vim.api.nvim_create_autocmd('BufEnter', {
    group = vim.api.nvim_create_augroup('custom-term-enter', { clear = true }),
    pattern = 'term://*',
    command = 'startinsert',
})
-- <A-h/j/k/l> moves between windows, also straight out of a terminal.
-- At the edge of neovim it moves on to the next tmux pane (tmux sends <A-h/j/k/l> to nvim, see ~/.tmux.conf)
local tmux_direction = { h = 'L', j = 'D', k = 'U', l = 'R' }
-- Returns the keys that move to the window in the direction of `key`, or moves to the tmux pane
-- (and returns nothing) when there is no window in that direction
local function go_to_window(key, window_keys)
    return function()
        if vim.fn.winnr(key) == vim.fn.winnr() and vim.env.TMUX then
            vim.fn.system({ 'tmux', 'select-pane', '-' .. tmux_direction[key] })
            return ''
        end
        return window_keys .. key
    end
end
for _, key in ipairs({ 'h', 'j', 'k', 'l' }) do
    local options = { expr = true, desc = 'Go to window ' .. key }
    vim.keymap.set('n', '<A-' .. key .. '>', go_to_window(key, '<C-w>'), options)
    vim.keymap.set('t', '<A-' .. key .. '>', go_to_window(key, [[<C-\><C-n><C-w>]]), options)
end
-- open a small terminal
vim.keymap.set("n", "<leader>ts", function() 
    vim.cmd.vnew()
    vim.cmd.term()
    vim.cmd.wincmd("J")
    vim.api.nvim_win_set_height(0,10)
end, { desc = 'Open small terminal' })
-- ============================== Execute lua =============================
vim.keymap.set("n", "<leader><leader>x", "<cmd>source %<CR>", { desc = 'Source current file' })
vim.keymap.set("n", "<leader>x", ":.lua<CR>", { desc = 'Execute line as lua' })
vim.keymap.set("v", "<leader>x", ":lua<CR>", { desc = 'Execute selection as lua' })

-- custom listener to highlight text on yanking
vim.api.nvim_create_autocmd('TextYankPost', {
    desc = 'Highlight when yanking text',
    group = vim.api.nvim_create_augroup('kickstart-highlight-yank', {clear = true}),
    callback = function()
        vim.hl.on_yank()
    end
})



-- Automatically check if files changed when gaining focus or entering a buffer
vim.opt.autoread = true
vim.api.nvim_create_autocmd({ "FocusGained", "BufEnter", "CursorHold" }, {
  pattern = "*",
  command = "silent! checktime",
})



-- ===============================iText shortcuts=============
-- :ReplacePdfFiles / :ReplacePdfFilesAndQuit / <leader>rpd -> lua/itext-replace-pdf.lua
-- :OpenCmp                                                 -> lua/itext-open-cmp.lua
require('itext-replace-pdf')
require('itext-open-cmp')

-- :Wsp <name> opens the java and dotnet repo of <name> next to each other -> lua/workspaces.lua
require('workspaces')

-- =============================== Fennel generated functions =============
-- Every function exported from lua/generated/*.lua becomes:
--   * a global   -> :lua hello("guust") / :lua hello_window()
--   * a command  -> :Hello guust       / :HelloWindow
-- (command names may only contain letters/digits, so foo_bar -> FooBar)
local function to_command_name(name)
    return (name:gsub('(%a)([%w]*)_?', function(first, rest)
        return first:upper() .. rest
    end))
end


local generated_dir = vim.fn.stdpath('config') .. '/lua/generated'
for _, file in ipairs(vim.fn.glob(generated_dir .. '/*.lua', false, true)) do
    local modname = vim.fn.fnamemodify(file, ':t:r')
    local ok, mod = pcall(require, 'generated.' .. modname)
    if not ok then
        vim.notify('failed to load generated.' .. modname .. ': ' .. tostring(mod), vim.log.levels.WARN)
    elseif type(mod) == 'table' then
        for name, fn in pairs(mod) do
            if type(fn) == 'function' then
                if string.match(name, "^%u") then
                    _G[name] = fn
                    local cmd_ok, err = pcall(vim.api.nvim_create_user_command, to_command_name(name), function(o)
                        fn(unpack(o.fargs))
                    end, { nargs = '*' })
                    if not cmd_ok then
                        vim.notify('could not create command for ' .. name .. ': ' .. tostring(err), vim.log.levels.WARN)
                    end
                end
            end
        end
    end
end
