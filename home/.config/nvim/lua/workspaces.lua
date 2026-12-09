-- :Wsp <name> opens a workspace in a new tab: the java and the dotnet repo of <name> next to each other.
--
-- Repos are expected at <ROOT>/java/<name> (left) and <ROOT>/sharp/<name> (right), a missing one is skipped.
-- Every window gets the repo as its own working directory, so the pickers (<leader>ff, <leader>fg) search that repo.

local ROOT = vim.fs.normalize('~/work/working')
local SIDES = { 'java', 'sharp' }  -- from left to right

local function repo_path(side, name)
    return vim.fs.joinpath(ROOT, side, name)
end

--- Names of all the repos that exist in at least one of the sides, used for completion.
local function workspace_names()
    local names = {}
    for _, side in ipairs(SIDES) do
        for name, type in vim.fs.dir(vim.fs.joinpath(ROOT, side)) do
            if type == 'directory' and vim.uv.fs_stat(vim.fs.joinpath(repo_path(side, name), '.git')) then
                names[name] = true
            end
        end
    end

    local sorted = vim.tbl_keys(names)
    table.sort(sorted)
    return sorted
end

local function open_workspace(name)
    local repos = {}
    for _, side in ipairs(SIDES) do
        local path = repo_path(side, name)
        if vim.fn.isdirectory(path) == 1 then
            table.insert(repos, path)
        end
    end

    if #repos == 0 then
        vim.notify('no repo named ' .. name .. ' in ' .. ROOT .. '/{' .. table.concat(SIDES, ',') .. '}', vim.log.levels.ERROR)
        return
    end

    for i, path in ipairs(repos) do
        if i == 1 then
            vim.cmd.tabedit(path)
        else
            vim.cmd.vsplit(path)
        end
        vim.cmd.lcd(path)
    end
end

vim.api.nvim_create_user_command('Wsp', function(opts)
    open_workspace(opts.args)
end, {
    nargs = 1,
    desc = 'Open the java and dotnet repo of a workspace next to each other in a new tab',
    complete = function(arg_lead)
        return vim.tbl_filter(function(name)
            return vim.startswith(name, arg_lead)
        end, workspace_names())
    end,
})

-- user commands have to start with a capital letter, this also allows typing :wsp
vim.cmd([[cnoreabbrev <expr> wsp getcmdtype() == ':' && getcmdline() ==# 'wsp' ? 'Wsp' : 'wsp']])
