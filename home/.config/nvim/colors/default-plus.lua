-- The default colorscheme with a bit of color for keywords and types
vim.cmd.colorscheme('default')
vim.g.colors_name = 'default-plus'

-- reuse the colors of the default palette: 'Light' ones for a dark background, 'Dark' ones for a light background
local shade = vim.o.background == 'dark' and 'Light' or 'Dark'

vim.api.nvim_set_hl(0, 'Keyword', { fg = 'Nvim' .. shade .. 'Magenta' })
vim.api.nvim_set_hl(0, 'Type', { fg = 'Nvim' .. shade .. 'Blue' })
-- jdtls marks modifiers (public, static, ...) as types, show them as keywords like treesitter does
vim.api.nvim_set_hl(0, '@lsp.type.modifier', { link = 'Keyword' })
