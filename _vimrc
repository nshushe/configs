" Don't redraw while executing macros/scripts
set lazyredraw

" Stop syntax highlighting after 300 columns (big help with minified/very long lines)
set synmaxcol=300

" Faster key code timeout (matters mostly for terminal mode / escape sequences)
set ttimeout
set ttimeoutlen=50

" Use DirectX rendering in gvim for smoother text drawing
set renderoptions=type:directx

" 1. Use PowerShell as the shell (so :term opens PowerShell, not cmd)
set shell=powershell.exe

" 2. No swap / backup files
set noswapfile
set nobackup
set nowritebackup

" 3. Persistent undo (stored in a dedicated folder, created if missing)
let s:undodir = expand('$HOME/vimfiles/undo')
if !isdirectory(s:undodir)
  call mkdir(s:undodir, 'p')
endif
let &undodir = s:undodir
set undofile

" 4. Sync with the Windows clipboard, but deletes never touch it
set clipboard=unnamed
nnoremap x "_x
nnoremap X "_X
nnoremap d "_d
nnoremap D "_D
vnoremap d "_d
vnoremap x "_x

" 5. :PS opens PowerShell in a vertical split on the right
" command! PS rightbelow vertical terminal
command! PS call term_start('powershell.exe', {'cwd': (expand('%:p:h') ==# '' ? getcwd() : expand('%:p:h')), 'vertical': 1}) | wincmd L

" Syntax highlighting and filetype-based indenting
syntax on
filetype plugin indent on

" Keep the previous line's indent when starting a new line
set autoindent

" Indent width
set shiftwidth=2

" Colorscheme (after syntax on)
colorscheme peachpuff

" :CP inserts the competitive programming starter
function! s:CPStarter() abort
  let l:lines = [
    \ '#include <bits/stdc++.h>',
    \ 'using namespace std;',
    \ 'using ll=long long;',
    \ '#define endl ''\n''',
    \ '#define sz(x) (int)(x).size()',
    \ '#define all(x) begin(x), end(x)',
    \ 'll MOD = 1e9+7;',
    \ '',
    \ 'void solve(){',
    \ '  ',
    \ '}',
    \ '__attribute__ ((warning ("FILE IS USED")))',
    \ 'void fileIO(string name = ""){',
    \ '  if (name.empty()) return;',
    \ '',
    \ '  freopen((name + ".in").c_str(), "r", stdin);',
    \ '  freopen((name + ".out").c_str(), "w", stdout);',
    \ '}',
    \ 'int main(){',
    \ '  ios_base::sync_with_stdio(false);',
    \ '  cin.tie(0);',
    \ '  // fileIO();',
    \ '',
    \ '  // int t; cin >> t; while (t--)',
    \ '  solve();',
    \ '  return 0;',
    \ '}'
    \ ]
  if line('$') == 1 && getline(1) ==# ''
    call setline(1, l:lines)
  else
    call append(line('.'), l:lines)
  endif
  let l:n = search('^void solve', 'w')
  call cursor(l:n + 1, 1)
  startinsert!
endfunction

command! CP call s:CPStarter()

" ============================================================
" C++ compile / run panel  (:CMP  :RUN  :INP)
" ============================================================
let g:cp_pch = 'C:/Users/sol/Codes/pch'
let g:cp_flags = ['-std=c++17', '-pipe', '-Wall', '-Wextra', '-Wfatal-errors',
      \ '-Wshadow', '-Wconversion', '-Wfloat-equal', '-Wduplicated-cond',
      \ '-Wlogical-op', '-Wshift-overflow=2']

let s:src_win = 0
let s:job = v:null

" Windows crash codes -> plain English
let s:crash = {
      \ '3':          'Aborted (abort() or failed assert / terminate)',
      \ '3221225477': 'Segmentation fault (invalid memory access)',
      \ '3221225725': 'Stack overflow (infinite or too deep recursion)',
      \ '3221225620': 'Division by zero',
      \ '3221226505': 'Fast-fail / stack buffer overrun',
      \ '3221226356': 'Heap corruption',
      \ }

function! s:Back() abort
  call win_gotoid(s:src_win)
endfunction

function! s:Ready() abort
  if get(b:, 'cp_panel', 0)
    call s:Back()
  endif
  if expand('%') ==# ''
    echo 'Save the file first'
    return 0
  endif
  if &filetype !=# 'cpp'
    echo 'Not a C++ file'
    return 0
  endif
  if &modified
    write
  endif
  return 1
endfunction

" kill the running job and close any old panel
function! s:Close() abort
  if s:job isnot v:null && job_status(s:job) ==# 'run'
    call job_stop(s:job)
  endif
  let s:job = v:null
  for l:b in getbufinfo()
    if getbufvar(l:b.bufnr, 'cp_panel', 0)
      silent! execute 'bwipeout!' l:b.bufnr
    endif
  endfor
endfunction

" open an empty panel on the right half of the screen
function! s:OpenPanel() abort
  let s:src_win = win_getid()
  call s:Close()
  botright vnew
  execute 'vertical resize ' . (&columns / 2)
  setlocal buftype=nofile bufhidden=wipe noswapfile nobuflisted nonumber
  let b:cp_panel = 1
  silent! file cp-output
  nnoremap <buffer> <silent> <CR> :call <SID>Jump()<CR>
  nnoremap <buffer> <silent> q :close<CR>
  return bufnr('%')
endfunction

" Enter on a "file.cpp:12:5: error" line jumps to it in the code window
function! s:Jump() abort
  let l:m = matchlist(getline('.'), '^\(.\{-}\):\(\d\+\):\(\d\+\)')
  if empty(l:m)
    return
  endif
  if win_gotoid(s:src_win)
    if fnamemodify(l:m[1], ':t') ==# expand('%:t')
      call cursor(str2nr(l:m[2]), str2nr(l:m[3]))
    else
      echo 'Error is in another file: ' . l:m[1]
    endif
  endif
endfunction

function! s:Finish(buf, label, status, timer) abort
  if !bufexists(a:buf)
    return
  endif
  let l:st = a:status < 0 ? a:status + 4294967296 : a:status
  let l:reason = get(s:crash, string(l:st), '')
  if a:label ==# 'compile'
    let l:msg = l:st == 0 ? '>>> Compiled OK' : '>>> Compilation failed (exit ' . l:st . ')'
  elseif l:st == 0
    let l:msg = '>>> Finished (exit 0)'
  else
    let l:msg = '>>> Exited with code ' . l:st
    if l:reason !=# ''
      let l:msg .= ' - ' . l:reason
    endif
  endif
  call setbufvar(a:buf, '&modifiable', 1)
  call appendbufline(a:buf, '$', ['', l:msg])
  call setbufvar(a:buf, '&modifiable', 0)
  let l:w = bufwinid(a:buf)
  if l:w != -1
    call win_execute(l:w, 'normal! G')
  endif
endfunction

function! s:Done(buf, label, job, status) abort
  " small delay so the last output lines are in the buffer first
  call timer_start(100, function('s:Finish', [a:buf, a:label, a:status]))
endfunction

function! s:RunJob(cmd, extra, label) abort
  let l:buf = s:OpenPanel()
  let l:opts = extend({
        \ 'cwd': expand('#' . s:src_win . ':p:h'),
        \ 'out_io': 'buffer', 'out_buf': l:buf, 'out_modifiable': 0,
        \ 'out_msg': 0, 'err_io': 'out',
        \ 'exit_cb': function('s:Done', [l:buf, a:label]),
        \ }, a:extra)
  let s:job = job_start(a:cmd, l:opts)
  if job_status(s:job) ==# 'fail'
    echo 'Could not start: ' . a:cmd[0]
  endif
  call s:Back()
endfunction

function! s:HasExe() abort
  if !filereadable(expand('%:p:r') . '.exe')
    echo 'No program yet - run :CMP first'
    return 0
  endif
  return 1
endfunction

" :CMP - compile
function! s:Cmp() abort
  if !s:Ready() | return | endif
  let l:cmd = ['g++'] + g:cp_flags
        \ + ['-I', g:cp_pch, expand('%:t'), '-o', expand('%:t:r') . '.exe']
  " cwd is taken from the source window, so run the job from there
  call s:RunJobIn(expand('%:p:h'), l:cmd, {}, 'compile')
endfunction

" :RUN - run with the clipboard as input
function! s:Run() abort
  if !s:Ready() | return | endif
  if !s:HasExe() | return | endif
  let l:lines = split(getreg('*'), '\r\?\n', 1)
  if l:lines[-1] !=# ''
    call add(l:lines, '')
  endif
  let l:tmp = tempname()
  call writefile(l:lines, l:tmp, 'b')
  call s:RunJobIn(expand('%:p:h'), [expand('%:p:r') . '.exe'],
        \ {'in_io': 'file', 'in_name': l:tmp}, 'run')
endfunction

" :INP - run in a real terminal and type the test case yourself
function! s:InpDone(job, status) abort
  if get(b:, 'cp_panel', 0)
    call timer_start(100, {-> s:Back()})
  endif
endfunction

function! s:Inp() abort
  if !s:Ready() | return | endif
  if !s:HasExe() | return | endif
  let l:dir = expand('%:p:h')
  let l:exe = expand('%:p:r') . '.exe'
  let s:src_win = win_getid()
  call s:Close()
  botright vnew
  execute 'vertical resize ' . (&columns / 2)
  call term_start([l:exe], {'curwin': 1, 'cwd': l:dir,
        \ 'exit_cb': function('s:InpDone')})
  let b:cp_panel = 1
endfunction

" RunJob variant that takes the working directory explicitly
function! s:RunJobIn(dir, cmd, extra, label) abort
  let l:buf = s:OpenPanel()
  let l:opts = extend({
        \ 'cwd': a:dir,
        \ 'out_io': 'buffer', 'out_buf': l:buf, 'out_modifiable': 0,
        \ 'out_msg': 0, 'err_io': 'out',
        \ 'exit_cb': function('s:Done', [l:buf, a:label]),
        \ }, a:extra)
  let s:job = job_start(a:cmd, l:opts)
  if job_status(s:job) ==# 'fail'
    echo 'Could not start: ' . a:cmd[0]
  endif
  call s:Back()
endfunction

command! CMP call s:Cmp()
command! RUN call s:Run()
command! INP call s:Inp()

" set guioptions-=r
" set guioptions-=R
" set guioptions-=l
" set guioptions-=L
" set guioptions-=b
" set guioptions-=m
" set guioptions-=T
