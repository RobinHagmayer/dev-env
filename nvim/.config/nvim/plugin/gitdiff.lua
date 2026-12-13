-- :GitDiff [base] — review committed changes since the merge base. Neovim 0.12+.
local api = vim.api
local group = api.nvim_create_augroup("GitDiffReview", { clear = true })

local function colors()
  for side, palette in pairs({
    Old = { "#40252e", "#723846", "#ff939a" },
    New = { "#1e3631", "#285844", "#86dfac" },
  }) do
    api.nvim_set_hl(0, "Review" .. side, { bg = palette[1] })
    api.nvim_set_hl(0, "Review" .. side .. "Text", { bg = palette[2], bold = true })
    api.nvim_set_hl(0, "Review" .. side .. "Mark", { fg = palette[3], bold = true })
  end
  api.nvim_set_hl(0, "ReviewGap", { fg = "#303343", bg = "#1c1e2a" })
  api.nvim_set_hl(0, "ReviewFold", { fg = "#94a4bd", bg = "#262b3b" })
end
colors()
api.nvim_create_autocmd("ColorScheme", { group = group, callback = colors })

-- 'diffopt' is global. Use compact context only while visiting the review tab.
local function context(event)
  if event == "TabEnter" then
    vim.t.review_diffopt = vim.o.diffopt
    local opts = vim.o.diffopt:gsub("context:%d+", "context:3")
    vim.o.diffopt = opts:find("context:") and opts or opts .. ",context:3"
  elseif vim.t.review_diffopt then
    vim.o.diffopt = vim.t.review_diffopt
  end
end
api.nvim_create_autocmd({ "TabEnter", "TabLeave" }, {
  group = group,
  callback = function(ev)
    if vim.t.review_diffopt then
      context(ev.event)
    end
  end,
})

local function git(root, ...)
  local result = vim.system({ "git", "-C", root, ... }):wait()
  if result.code ~= 0 then
    error(vim.trim(result.stderr), 0)
  end
  return result.stdout
end

-- Raw records pin both blob IDs, even if the user changes branches mid-review.
-- NUL delimiters preserve tabs, spaces and newlines in paths.
local function changes(root, base)
  local output = git(
    root,
    "diff",
    "--raw",
    "--numstat",
    "-z",
    "--no-abbrev",
    "--find-renames",
    "--no-ext-diff",
    "--no-textconv",
    "--no-relative",
    "--end-of-options",
    base .. "...HEAD",
    "--"
  )
  local next_field = output:gmatch("([^%z]*)%z")
  local files = {}
  local field = next_field()
  while field and field:sub(1, 1) == ":" do
    local a, b, old, new, kind = field:match("^:(%d+) (%d+) (%x+) (%x+) (%u)")
    local path = next_field()
    local renamed = kind == "R" or kind == "C"
    local dest = renamed and next_field() or path
    table.insert(files, {
      kind = kind,
      left = { mode = a, id = old, path = path },
      right = { mode = b, id = new, path = dest },
    })
    field = next_field()
  end
  for _, file in ipairs(files) do
    local added, removed, path = field:match("^(%S+)\t(%S+)\t(.*)$")
    if path == "" then -- A rename has two extra NUL-terminated paths.
      next_field()
      next_field()
    end
    file.added, file.removed = added, removed
    field = next_field()
  end
  return files
end

local function snapshot(root, blob, binary)
  if blob.mode == "000000" then
    return {}
  end
  if blob.mode == "160000" then
    return { "Submodule " .. blob.id }
  end
  if binary then
    return { "Binary file · " .. blob.id:sub(1, 10) }
  end
  if tonumber(git(root, "cat-file", "-s", blob.id)) > 2 * 1024 * 1024 then
    return { "Large file · " .. blob.id:sub(1, 10) }
  end
  local data = git(root, "cat-file", "blob", blob.id)
  local lines = vim.split(data, "\n", { plain = true })
  if lines[#lines] == "" then
    table.remove(lines)
  end
  return lines
end

local function pane(win, blob, lines, old, label, count, footer)
  local side = old and "ReviewOld" or "ReviewNew"
  local sign = old and "−" or "+"
  local buf = api.nvim_create_buf(false, true)
  vim.bo[buf].bufhidden = "wipe"
  api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  vim.bo[buf].modifiable = false
  vim.bo[buf].readonly = true
  api.nvim_win_set_buf(win, buf)

  local ft = vim.filetype.match({ filename = blob.path })
  if ft and not pcall(vim.treesitter.start, buf, vim.treesitter.language.get_lang(ft) or ft) then
    vim.bo[buf].syntax = ft
  end
  api.nvim_win_call(win, function()
    vim.cmd.diffthis()
    local o = vim.opt_local
    o.relativenumber, o.number, o.cursorline = false, true, false
    o.signcolumn, o.foldcolumn, o.scrolloff = "no", "0", 3
    o.list = false
    o.foldenable, o.foldlevel = true, 0
    o.foldtext = "'  ⋯  ' .. (v:foldend - v:foldstart + 1) .. ' unchanged lines'"
    o.fillchars = { diff = "╱", fold = " " }
    o.winhighlight = {
      DiffAdd = side,
      DiffChange = side,
      DiffText = side .. "Text",
      DiffTextAdd = side .. "Text",
      DiffDelete = "ReviewGap",
      Folded = "ReviewFold",
    }
    o.statuscolumn = " %l %#"
      .. side
      .. "Mark#%{v:virtnum == 0 && diff_hlID(v:lnum,1) ? '"
      .. sign
      .. "' : ' '} "
    local title = vim.fn.strtrans(label .. "  ·  " .. blob.path):gsub("%%", "%%%%")
    local stat = count == "-" and "Binary" or sign .. " " .. count
    o.winbar = " %#" .. side .. "Mark#" .. stat .. "%*  %<" .. title
    o.statusline = footer
  end)
  return buf
end

local function review(base)
  local root = vim.fs.root(0, ".git") or vim.fn.getcwd()
  if base == "" then
    local ok, ref = pcall(git, root, "symbolic-ref", "--short", "refs/remotes/origin/HEAD")
    base = ok and vim.trim(ref) or "origin/master"
  end
  local files = changes(root, base)
  if #files == 0 then
    return vim.notify("No committed changes since " .. base)
  end
  local head = vim.trim(git(root, "rev-parse", "--abbrev-ref", "HEAD"))
  local initial = vim.fs.relpath(root, api.nvim_buf_get_name(0))
  local start = 1
  for i, file in ipairs(files) do
    if file.right.path == initial then
      start = i
    end
  end

  vim.cmd.tabnew()
  context("TabEnter")
  local tab = api.nvim_get_current_tabpage()
  local left = api.nvim_get_current_win()
  vim.bo.bufhidden = "wipe"
  vim.cmd("rightbelow vsplit")
  local right = api.nvim_get_current_win()

  local function show(i)
    if api.nvim_get_current_tabpage() ~= tab then
      return
    end
    if not api.nvim_win_is_valid(left) or not api.nvim_win_is_valid(right) then
      return vim.notify("Close this review with q and reopen :GitDiff to restore both panes.")
    end
    local file = files[i]
    local binary = file.added == "-"
    local before = snapshot(root, file.left, binary)
    local after = snapshot(root, file.right, binary)
    local kinds = {
      M = "Modified",
      A = "Added",
      D = "Deleted",
      R = "Renamed",
      C = "Copied",
      T = "Type changed",
    }
    local status = kinds[file.kind] or file.kind
    if file.left.mode ~= file.right.mode and file.kind == "M" then
      status = status .. "  " .. file.left.mode .. " → " .. file.right.mode
    end
    local footer = (" %s  %d/%d %%= [f ]f files   gf pick   [c ]c changes   za fold   q close "):format(
      status,
      i,
      #files
    )
    vim.cmd("diffoff!")
    local a = pane(left, file.left, before, true, base, file.removed, footer)
    local b = pane(right, file.right, after, false, head, file.added, footer)
    vim.cmd.diffupdate()
    local function map(key, action, desc)
      for _, buf in ipairs({ a, b }) do
        vim.keymap.set("n", key, action, { buffer = buf, desc = desc })
      end
    end
    map("]f", function()
      show(i % #files + 1)
    end, "Next changed file")
    map("[f", function()
      show((i - 2) % #files + 1)
    end, "Previous changed file")
    map("gf", function()
      vim.ui.select(files, {
        prompt = "Changed files · " .. base .. "…HEAD",
        format_item = function(f)
          return ("%s  %s  +%s −%s"):format(
            f.kind,
            vim.fn.strtrans(f.right.path),
            f.added,
            f.removed
          )
        end,
      }, function(_, index)
        if index then
          show(index)
        end
      end)
    end, "Pick changed file")
    map("q", function()
      if vim.fn.tabpagenr("$") == 1 then
        vim.cmd.tabnew()
        vim.cmd.tabprevious()
      end
      vim.cmd.tabclose()
    end, "Close review")
  end
  show(start)
end

api.nvim_create_user_command("GitDiff", function(opts)
  local ok, err = pcall(review, opts.args)
  if not ok then
    vim.notify("GitDiff: " .. tostring(err), vim.log.levels.ERROR)
  end
end, { nargs = "?", desc = "Review base...HEAD side by side" })
vim.keymap.set("n", "<leader>gd", "<cmd>GitDiff<cr>", { desc = "Review branch diff" })
