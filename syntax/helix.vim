" Vim syntax file
" Language: Helix
" URL:      https://github.com/arjpeg/helix
"
" Token set mirrors src/lexer/token.rs + src/lexer/mod.rs.

if exists("b:current_syntax")
  finish
endif

" all 20 reserved words in Keyword::try_from
syn keyword helixKeyword     return break continue in
syn keyword helixStatement   print assert
syn keyword helixConditional if else match
syn keyword helixLabel       case
syn keyword helixRepeat      while
syn keyword helixOperatorKw  and or
syn keyword helixBoolean     true false

" a syn-match starting at the keyword would lose to the syn-keyword, so hand off
" to the name that follows via nextgroup instead
" a lambda has no name, so `fn` hands off to the parameter list directly
syn keyword helixKeyword fn     nextgroup=helixMethodOwner,helixFuncDef,helixParams skipwhite
syn keyword helixKeyword let    nextgroup=helixBinding skipwhite
syn keyword helixRepeat  for    nextgroup=helixBinding skipwhite
syn keyword helixInclude import nextgroup=helixModule  skipwhite
syn keyword helixStructure struct nextgroup=helixStructDef skipwhite

" \k respects 'iskeyword', which in nvim covers unicode letters — matching the
" lexer's is_xid_start/is_xid_continue closely enough.
" the trailing lookahead keeps this off `fn point:dbg(p)`, where the first name
" is the struct rather than the function — \> forces the whole name to be tested,
" since without it \k\+ would backtrack to a shorter match that clears the ':'
syn match helixFuncDef  contained "\d\@!\k\+\>\%(\s*:\)\@!" nextgroup=helixParams skipwhite

" `fn point:dbg(p)` attaches dbg to point, so the qualifier names a struct and is
" coloured as one. the two matches are mutually exclusive, so their order in
" `fn`'s nextgroup does not decide the tie
syn match helixMethodOwner contained "\d\@!\k\+\>\ze\s*:" nextgroup=helixMethodSep skipwhite
syn match helixMethodSep   contained ":" nextgroup=helixFuncDef skipwhite

" `struct point { x, y }`
syn match  helixStructDef contained "\d\@!\k\+" nextgroup=helixFields skipwhite
syn region helixFields    contained matchgroup=helixBracket
      \ start="{" end="}" contains=helixField,helixDelimiter

" the parameter list of a declaration or lambda. only the declaration site can
" be found this way — a parameter used in the body is indistinguishable from any
" other identifier without resolving scopes, so it stays helixIdentifier.
syn region helixParams contained matchgroup=helixBracket
      \ start="(" end=")" contains=helixParam,helixDelimiter
syn match helixParam contained "\d\@!\k\+"
" field name in a struct declaration, which carries the accent like a parameter
syn match helixField contained "\d\@!\k\+"
" binding name introduced by `let x = ...` / `for x in ...`
syn match helixBinding  contained "\d\@!\k\+"
" module named by `import m;`
syn match helixModule   contained "\d\@!\k\+"

" every identifier gets a group, so a binding keeps its color where it is used.
" defined before the specific matches below: on a tie vim picks the item defined
" last, so a call or a module qualifier still wins over this
syn match helixIdentifier "\<\d\@!\k\+\>"

" `p:x` reads a field, and the same syntax reaches a method. this also matches
" the item in `m::item`, which is why helixModuleItem is defined after it —
" likewise helixFuncCall, so `p:sum()` reads as the call it is.
" the ':' must sit tight against both sides, since the same token ends a `case`
" pattern: the body of `case 1: expr` is not a field, and is told apart only by
" the space. a body jammed against the colon (`case 1:expr`) is read as one
syn match helixField "\%(\S:\)\@<=\d\@!\k\+"

" `m::item`: the qualifier shares its group with the name in the import. every
" stdlib name lives behind a module now, so there is no global builtin list to
" highlight — `length` on its own is an ordinary identifier.
syn match helixModule     "\<\d\@!\k\+\>\ze\s*::"
" lookbehind rather than \zs, so the match really starts at the item and the
" later-defined helixFuncCall wins the tie on `m::f(x)`
syn match helixModuleItem "\%(::\s*\)\@<=\d\@!\k\+"

" identifier in call position; syn-keyword outranks syn-match, so `if (x)` keeps
" its own group
syn match helixFuncCall "\<\d\@!\k\+\>\ze\s*("

" ints and floats; no exponents, and a trailing '.' is legal ("4." parses)
syn match helixNumber "\<\d\+\%(\.\d*\)\?"
" next_number() rejects a literal followed by xid_continue, e.g. 12abc / 1e5
syn match helixNumberError "\<\d\+\%(\.\d*\)\?[[:alpha:]_]\k*"

" `.ok` is an atom: a '.' and the name it carries, equal to nothing but itself.
" a number claims the '.' that follows it, and starts earlier on the line, so
" helixNumber still wins the whole of `4.5`
syn match helixAtom "\.\k\+"

" escapes next_string() accepts: \n \t \e \\ \%  — everything else is an error
syn match helixEscape      contained "\\[nte\\%]"
syn match helixEscapeError contained "\\\%([nte\\%]\)\@!."
" %v placeholder consumed by write()
syn match helixFormat      contained "%v"

" strings are single-line and may be delimited by ' or "; there is no \" escape,
" so a quote always closes its own string
syn match helixStringError +"[^"]*$\|'[^']*$+
syn region helixString start=+"+ end=+"+ oneline contains=helixEscape,helixEscapeError,helixFormat
syn region helixString start=+'+ end=+'+ oneline contains=helixEscape,helixEscapeError,helixFormat

" ':' and '::' are OpKinds, though neither takes an expression on the right:
" ':' separates an instance from a field, '::' a module from an item. '::' leads
" the alternation so it is never read as two field separators
syn match helixOperator "::\|[!<>=]=\|[-+*/%!<>=:]"
syn match helixDelimiter "[;,]"
" treesitter calls these @punctuation.bracket, which gruvbox routes to Delimiter
syn match helixBracket "[(){}\[\]]"

syn match helixComment "#.*$" contains=@Spell,helixTodo
syn keyword helixTodo contained TODO FIXME XXX NOTE

hi def link helixKeyword     Keyword
hi def link helixStatement   Statement
hi def link helixConditional Conditional
hi def link helixLabel       Label
hi def link helixRepeat      Repeat
hi def link helixOperatorKw  Operator
hi def link helixBoolean     Boolean
hi def link helixInclude     Include
hi def link helixStructure   Structure
hi def link helixModule      Type
hi def link helixModuleItem  Identifier
" a struct is a type, whether it is being declared or gaining a method
hi def link helixStructDef   Type
hi def link helixMethodOwner Type
hi def link helixMethodSep   Operator
hi def link helixFuncDef     Function
hi def link helixFuncCall    Function
" parameters and fields carry the accent; ordinary bindings and uses stay foreground
hi def link helixParam       Identifier
hi def link helixField       Identifier
hi def link helixBinding     Normal
hi def link helixIdentifier  Normal
hi def link helixNumber      Number
hi def link helixNumberError Error
" an atom is a literal that names itself, which is what Constant is for
hi def link helixAtom        Constant
hi def link helixString      String
hi def link helixStringError Error
hi def link helixEscape      SpecialChar
hi def link helixEscapeError Error
hi def link helixFormat      SpecialChar
hi def link helixOperator    Operator
hi def link helixDelimiter   Delimiter
hi def link helixBracket     Delimiter
hi def link helixComment     Comment
hi def link helixTodo        Todo

let b:current_syntax = "helix"
