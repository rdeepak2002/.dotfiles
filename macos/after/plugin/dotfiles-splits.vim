" Portable split resizing for Vim and Neovim. Preserve existing mappings.
if maparg('<C-Left>', 'n') ==# ''
  nnoremap <silent> <C-Left> :vertical resize -2<CR>
endif
if maparg('<C-Right>', 'n') ==# ''
  nnoremap <silent> <C-Right> :vertical resize +2<CR>
endif
