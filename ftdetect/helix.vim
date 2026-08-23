" *.hx defaults to haxe in $VIMRUNTIME/filetype.vim; ftdetect/ is sourced
" afterwards, so this autocmd runs last and wins.
autocmd BufRead,BufNewFile *.hx set filetype=helix
