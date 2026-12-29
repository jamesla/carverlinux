{ pkgs, ... }:
{
  enable = true;
  viAlias = true;
  vimAlias = true;
  withRuby = false;
  withPython3 = false;

  extraConfig = ''
    map <Space> <Leader>
    set noswapfile
    set number relativenumber
    set clipboard+=unnamedplus
    set tabstop=2
    set shiftwidth=2
    set expandtab
    set smartindent
    set cursorline
    hi cursorline cterm=none term=none
    autocmd WinEnter * setlocal cursorline
    autocmd WinLeave * setlocal nocursorline
    highlight CursorLine guibg=#303000 ctermbg=234
  '';

  plugins = [
    {
      plugin = pkgs.vimPlugins.nvim-lspconfig;
      config = ''
        vim.keymap.set('n', '<space>e', vim.diagnostic.open_float)
        vim.keymap.set('n', '[d', vim.diagnostic.goto_prev)
        vim.keymap.set('n', ']d', vim.diagnostic.goto_next)
        vim.keymap.set('n', '<space>q', vim.diagnostic.setloclist)

        vim.api.nvim_create_autocmd('LspAttach', {
          group = vim.api.nvim_create_augroup('UserLspConfig', {}),
          callback = function(ev)
            vim.bo[ev.buf].omnifunc = 'v:lua.vim.lsp.omnifunc'

            local opts = { buffer = ev.buf }
            vim.keymap.set('n', 'gD', vim.lsp.buf.declaration, opts)
            vim.keymap.set('n', 'gd', vim.lsp.buf.definition, opts)
            vim.keymap.set('n', 'K', vim.lsp.buf.hover, opts)
            vim.keymap.set('n', 'gi', vim.lsp.buf.implementation, opts)
            vim.keymap.set('n', '<C-k>', vim.lsp.buf.signature_help, opts)
            vim.keymap.set('n', '<space>wa', vim.lsp.buf.add_workspace_folder, opts)
            vim.keymap.set('n', '<space>wr', vim.lsp.buf.remove_workspace_folder, opts)
            vim.keymap.set('n', '<space>wl', function()
              print(vim.inspect(vim.lsp.buf.list_workspace_folders()))
            end, opts)
            vim.keymap.set('n', '<space>D', vim.lsp.buf.type_definition, opts)
            vim.keymap.set('n', '<space>rn', vim.lsp.buf.rename, opts)
            vim.keymap.set({ 'n', 'v' }, '<space>ca', vim.lsp.buf.code_action, opts)
            vim.keymap.set('n', 'gr', vim.lsp.buf.references, opts)
            vim.keymap.set('n', '<space>f', function()
              vim.lsp.buf.format { async = true }
            end, opts)
          end,
        })
      '';
    }
    {
      plugin = pkgs.vimPlugins.nerdtree;
      config = ''
        -- Ctrl-h/j/k/l move between vim splits and herdr panes, the way
        -- vim-tmux-navigator does under tmux. Herdr desktop keeps the keys
        -- to itself, so there its vim-nav mod (packages/herdr-vim-nav.nix in
        -- nix-darwin, on the Mac showing this terminal) calls herdr_nav()
        -- over the socket below instead of typing them, and moves to the
        -- next pane when vim is at its edge.
        local function split_go(key) -- true when the cursor reached another split
          local win = vim.api.nvim_get_current_win()
          pcall(vim.cmd, 'wincmd ' .. key)
          return vim.api.nvim_get_current_win() ~= win
        end

        -- 1: vim took the key. 0: already at that edge, Herdr moves on.
        -- sent_ms is this machine's clock, read just before the call.
        function _G.herdr_nav(key, sent_ms)
          -- The mod stops waiting and moves on by itself; a request only
          -- reached later (vim was busy) must not move as well.
          local sec, usec = vim.uv.gettimeofday()
          if sec * 1000 + usec / 1000 - sent_ms > 300 then return 1 end
          local mode = vim.api.nvim_get_mode().mode
          if mode ~= 'n' and mode ~= 'nt' then
            -- Insert, visual, terminal: the key means what it does when typed.
            vim.api.nvim_input('<C-' .. key .. '>')
            return 1
          end
          return split_go(key) and 1 or 0
        end

        -- The keys as typed: outside Herdr desktop, or passed on by herdr_nav.
        for key, direction in pairs({ h = 'left', j = 'down', k = 'up', l = 'right' }) do
          vim.keymap.set('n', '<C-' .. key .. '>', function()
            if split_go(key) then return end
            if vim.env.HERDR_ENV then -- the herdr TUI
              vim.fn.system({ 'herdr', 'pane', 'focus', '--current', '--direction', direction })
            end
          end)
        end

        -- Where the vim-nav mod finds this terminal's nvim. One started in
        -- another nvim's :terminal ($NVIM) leaves the outer one in charge.
        if vim.env.HC_TERMINAL_ID and not vim.env.NVIM then
          local dir = vim.fn.expand('~/.local/state/herdr-vim-nav')
          local sock = dir .. '/' .. vim.env.HC_TERMINAL_ID .. '.sock'
          local function listen()
            vim.fn.mkdir(dir, 'p')
            pcall(vim.fn.serverstop, sock)
            -- Left behind by a crash, or taken by an nvim started while
            -- this one was suspended.
            vim.fn.delete(sock)
            pcall(vim.fn.serverstart, sock)
          end
          listen()
          vim.api.nvim_create_autocmd('VimResume', { callback = listen })
        end

        vim.keymap.set('n', '<C-n>', ':NERDTree<CR>')

        vim.api.nvim_create_autocmd('VimEnter', {
          callback = function()
            vim.cmd('NERDTree | wincmd p')
          end,
        })

        vim.api.nvim_create_autocmd('BufEnter', {
          callback = function()
            if vim.fn.tabpagenr('$') == 1 and vim.fn.winnr('$') == 1 then
              local nerdtree = vim.b.NERDTree
              if nerdtree ~= nil and nerdtree.isTabTree() then
                vim.cmd('quit')
              end
            end
          end,
        })
      '';
    }
    {
      plugin = pkgs.vimPlugins.vim-gitgutter;
      config = ''
        vim.opt.updatetime = 100
      '';
    }
    {
      plugin = pkgs.vimPlugins.mason-nvim;
      config = ''
        require("mason").setup()
      '';
    }
    {
      plugin = pkgs.vimPlugins.mason-lspconfig-nvim;
      config = ''
        require("mason-lspconfig").setup({
          ensure_installed = { "ts_ls", "eslint" }
        })

        local lspconfig = require('lspconfig')
        lspconfig.ts_ls.setup {}
        lspconfig.eslint.setup {}
      '';
    }
    {
      plugin = pkgs.vimPlugins.neoscroll-nvim;
      config = ''
        require('neoscroll').setup()
      '';
    }
    pkgs.vimPlugins.vim-sensible
    {
      plugin = pkgs.vimPlugins.telescope-nvim;
      config = ''
        vim.keymap.set('n', '<leader>ff', ':Telescope find_files<CR>')
        vim.keymap.set('n', '<leader>fg', ':Telescope live_grep<CR>')
        vim.keymap.set('n', '<leader>fb', ':Telescope buffers<CR>')
        vim.keymap.set('n', '<leader>fh', ':Telescope help_tags<CR>')
      '';
    }
  ];

  extraPackages = [
    pkgs.ripgrep
    pkgs.fd
  ];
}
