-- Language support: LSP (Java, C#), code completion and treesitter highlighting.
--
-- * mason.nvim installs the language servers and the tree-sitter cli (works on linux and windows)
--   -> :Mason to see what is installed
-- * nvim-lspconfig only provides the default server configs, they are enabled with vim.lsp.enable()
-- * nvim-treesitter installs the parsers for languages that do not ship with neovim
--
-- Requirements: a JDK (25+) for jdtls (see JDTLS_MIN_JAVA_VERSION), the dotnet sdk for roslyn and a C compiler for the parsers.
--
-- Default LSP keymaps of neovim (see :help lsp-defaults):
--   K hover, grn rename, gra code action, grr references, gri implementation,
--   grt type definition, gO document symbols, <C-s> signature help (insert mode),
--   [d / ]d previous / next diagnostic

-- mason package names, see :Mason
local MASON_PACKAGES = { 'jdtls', 'roslyn-language-server', 'tree-sitter-cli' }

-- lspconfig server names, see :help lspconfig-all
local LSP_SERVERS = { 'jdtls', 'roslyn_ls' }

-- parsers that do not ship with neovim (lua, vim, vimdoc, markdown, c and query do)
local TREESITTER_PARSERS = { 'java', 'c_sharp' }

-- ============================== MASON =============================
-- also puts the mason bin directory on $PATH so neovim can find the servers
require('mason').setup({
    registries = {
        'lua:mason-overrides', -- local fixes for broken upstream packages, see lua/mason-overrides/
        'github:mason-org/mason-registry',
    },
})

local function install_treesitter_parsers()
    -- does nothing for parsers that are already installed
    require('nvim-treesitter').install(TREESITTER_PARSERS)
end

--- Install the missing mason packages, the parsers are installed once the tree-sitter cli is available.
local function ensure_installed()
    local registry = require('mason-registry')
    registry.refresh(function()
        for _, name in ipairs(MASON_PACKAGES) do
            local package = registry.get_package(name)
            if package:is_installed() then
                if name == 'tree-sitter-cli' then
                    vim.schedule(install_treesitter_parsers)
                end
            elseif not package:is_installing() then
                vim.notify('mason: installing ' .. name)
                package:install({}, function(success, err)
                    vim.schedule(function()
                        if not success then
                            vim.notify('mason: failed to install ' .. name .. ': ' .. tostring(err), vim.log.levels.ERROR)
                            return
                        end
                        vim.notify('mason: installed ' .. name)
                        if name == 'tree-sitter-cli' then
                            install_treesitter_parsers()
                        end
                    end)
                end)
            end
        end
    end)
end
ensure_installed()

-- ============================== TREESITTER =============================
-- Start treesitter highlighting for every filetype that has a parser installed,
-- other filetypes keep the regular vim syntax highlighting.
vim.api.nvim_create_autocmd('FileType', {
    group = vim.api.nvim_create_augroup('custom-treesitter', { clear = true }),
    callback = function(ev)
        local lang = vim.treesitter.language.get_lang(ev.match)
        if lang and vim.treesitter.language.add(lang) then
            vim.treesitter.start(ev.buf, lang)
        end
    end,
})

-- ============================== LSP =============================
vim.diagnostic.config({
    virtual_lines = true,   -- show the diagnostic message on its own line below the line
    severity_sort = true,
})

-- jdtls itself needs java 25+ to run, the projects it opens can still target older java versions.
-- Uses $JDTLS_JAVA_HOME when set, otherwise the newest sdkman JDK of version 25 or higher.
local JDTLS_MIN_JAVA_VERSION = 25

local function jdtls_java_home()
    if vim.env.JDTLS_JAVA_HOME then
        return vim.env.JDTLS_JAVA_HOME
    end

    local sdkman_dir = vim.fs.normalize('~/.sdkman/candidates/java')
    local best_name, best_version
    for name, type in vim.fs.dir(sdkman_dir) do
        local version = tonumber(name:match('^(%d+)%.'))
        if type == 'directory' and version and version >= JDTLS_MIN_JAVA_VERSION
            and (not best_version or version > best_version) then
            best_name, best_version = name, version
        end
    end

    if not best_name then
        return nil
    end
    return vim.fs.joinpath(sdkman_dir, best_name)
end

-- Keep the eclipse metadata (.project, .classpath, .settings) in the jdtls workspace
-- instead of writing it into every project directory.
-- jdtls only reads this as a java system property, setting it in the lsp settings does nothing.
vim.lsp.config('jdtls', {
    cmd_env = {
        JAVA_TOOL_OPTIONS = '-Djava.import.generatesMetadataFilesAtProjectRoot=false',
    },
})

local jdtls_home = jdtls_java_home()
if jdtls_home then
    vim.lsp.config('jdtls', { cmd_env = { JAVA_HOME = jdtls_home } })
end

vim.lsp.enable(LSP_SERVERS)

-- ============================== COMPLETION =============================
-- menuone: also show the menu for a single match, noselect: do not insert anything until an item is picked,
-- popup: show the documentation of the selected item, fuzzy: fuzzy match the items
vim.opt.completeopt = { 'menuone', 'noselect', 'popup', 'fuzzy' }

-- Characters that open the completion menu while typing, on top of the trigger characters of the server (like '.')
local function word_characters()
    local chars = { '_' }
    for _, range in ipairs({ { 'a', 'z' }, { 'A', 'Z' }, { '0', '9' } }) do
        for byte = range[1]:byte(), range[2]:byte() do
            table.insert(chars, string.char(byte))
        end
    end
    return chars
end

vim.api.nvim_create_autocmd('LspAttach', {
    group = vim.api.nvim_create_augroup('custom-lsp-attach', { clear = true }),
    callback = function(ev)
        local client = vim.lsp.get_client_by_id(ev.data.client_id)
        if not client then
            return
        end

        vim.keymap.set('n', 'gd', vim.lsp.buf.definition, { buffer = ev.buf, desc = 'Go to definition' })

        if client:supports_method('textDocument/completion') then
            -- show completions as you type instead of only after a trigger character
            local provider = client.server_capabilities.completionProvider
            provider.triggerCharacters = vim.list_extend(provider.triggerCharacters or {}, word_characters())

            vim.lsp.completion.enable(true, client.id, ev.buf, { autotrigger = true })
            vim.keymap.set('i', '<C-Space>', vim.lsp.completion.get, { buffer = ev.buf, desc = 'Trigger completion' })
        end
    end,
})

-- <Tab> / <S-Tab> move through the completion menu, <C-y> accepts the selected item
vim.keymap.set('i', '<Tab>', function()
    return vim.fn.pumvisible() == 1 and '<C-n>' or '<Tab>'
end, { expr = true, desc = 'Next completion item' })
vim.keymap.set('i', '<S-Tab>', function()
    return vim.fn.pumvisible() == 1 and '<C-p>' or '<S-Tab>'
end, { expr = true, desc = 'Previous completion item' })
