-- Makes `iw` select a full ticket id like DEVSIX-10394 when the cursor is on one.
-- Everywhere else `iw` keeps its default behaviour.

-- Uppercase project key, a dash and a number, not part of a larger word
local TICKET_PATTERN = '%f[%w]%u[%u%d_]*%-%d+%f[%W]'

-- Returns the 1-based start and end byte column of the ticket under the cursor
local function find_ticket_under_cursor()
    local line = vim.api.nvim_get_current_line()
    local cursor_col = vim.api.nvim_win_get_cursor(0)[2] + 1
    local search_from = 1
    while true do
        local start_col, end_col = line:find(TICKET_PATTERN, search_from)
        if start_col == nil or start_col > cursor_col then
            return nil
        end
        if cursor_col <= end_col then
            return start_col, end_col
        end
        search_from = end_col + 1
    end
end

local function select_ticket()
    local start_col, end_col = find_ticket_under_cursor()
    if start_col == nil then
        return
    end
    local row = vim.api.nvim_win_get_cursor(0)[1]
    if vim.fn.mode():match('^[vV\22]') then
        vim.cmd('normal! \27')
    end
    vim.api.nvim_win_set_cursor(0, { row, start_col - 1 })
    vim.cmd('normal! v')
    vim.api.nvim_win_set_cursor(0, { row, end_col - 1 })
end

local function is_fresh_selection()
    local mode = vim.fn.mode(true)
    if mode:match('^no') then
        return true
    end
    -- In visual mode only take over when nothing is selected yet
    return vim.fn.line('v') == vim.fn.line('.') and vim.fn.col('v') == vim.fn.col('.')
end

vim.keymap.set({ 'o', 'x' }, 'iw', function()
    if vim.v.count > 1 or not is_fresh_selection() then
        return 'iw'
    end
    if find_ticket_under_cursor() == nil then
        return 'iw'
    end
    return '<Cmd>lua require("ticket-textobject").select_ticket()<CR>'
end, { expr = true, desc = 'Inner word or ticket id (DEVSIX-123)' })

return { select_ticket = select_ticket }
