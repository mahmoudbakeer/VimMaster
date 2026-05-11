local M = {}

local games = {
    {
        id = "kangaroo",
        name = "Kangaroo",
        icon = "🦘",
        title = "Kangaroo (Relative Jumps)",
        description = "Train exact vertical count motions by landing on a distant word without drifting.",
        required_keys = "[count]j, [count]k",
        victory = "Move from the start line to the target word using counted jumps.",
        difficulty_note = "Easy: 2-6 lines | Medium: 5-12 lines | Hard: 10-20 lines (bare j/k blocked)",
    },
    {
        id = "sniper",
        name = "Sniper",
        icon = "🎯",
        title = "Sniper (Inline Search)",
        description = "Build fast single-line targeting with f/t motions and repeat search discipline.",
        required_keys = "f, F, t, T, ;, ,",
        victory = "Land on the rightmost occurrence of the target character.",
        difficulty_note = "Easy: 1-3 targets | Medium: 3-5 targets | Hard: 4-7 targets (h/l blocked)",
    },
    {
        id = "surgeon",
        name = "Surgeon",
        icon = "🔧",
        title = "Surgeon (Text Objects)",
        description = "Replace the broken value with the fixed value through precise text objects.",
        required_keys = "ciw, ci\", ci), ci}, ci], ci'",
        victory = "Change the line into the exact target string using text objects.",
        difficulty_note = "Easy: 8 templates | Medium: 20 templates | Hard: all 32 templates (destructive edits blocked)",
    },
    {
        id = "ghost",
        name = "Ghost",
        icon = "👻",
        title = "Ghost (Bracket Jumps)",
        description = "Navigate nested structures with matching bracket and block motions.",
        required_keys = "%, f, t, [{, ]}",
        victory = "Land on the matching bracket chosen by the round.",
        difficulty_note = "Easy: 6 structures | Medium: 18 structures | Hard: all 32 structures (search blocked)",
    },
    {
        id = "ninja",
        name = "Ninja",
        icon = "🥷",
        title = "Ninja (File Navigation)",
        description = "Cross a large buffer using file-scale motions instead of repeated line steps.",
        required_keys = "gg, G, <C-d>, <C-u>, :{line}, {count}%",
        victory = "Reach the explicitly marked target line.",
        difficulty_note = "Easy: 40-55 lines | Medium: 55-75 lines | Hard: 70-100 lines (h/l blocked)",
    },
    {
        id = "ruler",
        name = "Ruler",
        icon = "📏",
        title = "Ruler (Yank/Paste Mastery)",
        description = "Master yanking and pasting with registers, counts, and text objects.",
        required_keys = "yy, yiw, yi\", p, P, dd, \"{reg}",
        victory = "Perform the exact yank/paste operation to transform the text.",
        difficulty_note = "Easy: 6 exercises | Medium: 18 exercises | Hard: all 30 exercises (destructive ops blocked)",
    },
}

local difficulties = { "Easy", "Medium", "Hard" }
local difficulty_icons = { Easy = "🟢", Medium = "🟡", Hard = "🔴" }

local state = {
    buf = nil,
    win = nil,
    stats_buf = nil,
    stats_win = nil,
    achievements_buf = nil,
    achievements_win = nil,
    selected = 1,
    difficulty = 1,
    tab = "games", -- "games", "stats", "achievements"
    ns = vim.api.nvim_create_namespace("vimmaster-ui"),
}

local function core()
    return require("vimmaster.init")
end

local function valid_window(win)
    return win and vim.api.nvim_win_is_valid(win)
end

local function valid_buffer(buf)
    return buf and vim.api.nvim_buf_is_valid(buf)
end

local function close_window(win)
    if valid_window(win) then
        pcall(vim.api.nvim_win_close, win, true)
    end
end

local function close_dashboard()
    close_window(state.win)
    state.win = nil
    state.buf = nil
end

local function close_stats()
    close_window(state.stats_win)
    state.stats_win = nil
    state.stats_buf = nil
end

local function close_achievements()
    close_window(state.achievements_win)
    state.achievements_win = nil
    state.achievements_buf = nil
end

local function centered_float(buf, title, width_ratio, height_ratio)
    local width = math.max(60, math.floor(vim.o.columns * width_ratio))
    local height = math.max(20, math.floor(vim.o.lines * height_ratio))

    width = math.min(width, vim.o.columns - 4)
    height = math.min(height, vim.o.lines - 4)

    local row = math.floor((vim.o.lines - height) / 2)
    local col = math.floor((vim.o.columns - width) / 2)

    return vim.api.nvim_open_win(buf, true, {
        relative = "editor",
        width = width,
        height = height,
        row = row,
        col = col,
        style = "minimal",
        border = "rounded",
        title = " " .. title .. " ",
        title_pos = "center",
    })
end

local function set_buffer_options(buf, filetype)
    vim.bo[buf].buftype = "nofile"
    vim.bo[buf].bufhidden = "wipe"
    vim.bo[buf].swapfile = false
    vim.bo[buf].modifiable = false
    vim.bo[buf].filetype = filetype or "vimmaster"
end

local function display_width(text)
    return vim.fn.strdisplaywidth(text or "")
end

local function fit(text, width)
    text = text or ""
    if width <= 0 then
        return ""
    end

    if display_width(text) <= width then
        return text .. string.rep(" ", width - display_width(text))
    end

    local trimmed = ""
    for _, char in ipairs(vim.fn.split(text, "\\zs")) do
        if display_width(trimmed .. char .. "...") > width then
            break
        end
        trimmed = trimmed .. char
    end

    return trimmed .. string.rep(".", math.min(3, width - display_width(trimmed)))
end

local function pad_right(text, width)
    text = text or ""
    local dw = display_width(text)
    if dw >= width then
        return text
    end
    return text .. string.rep(" ", width - dw)
end

local function difficulty()
    return difficulties[state.difficulty]
end

local function sync_config_difficulty()
    core().config.difficulty = difficulty()
end

local function game_stats(id)
    return core().stats.games[id] or { highest_streak = 0, best_streak = 0, played = 0, wins = 0 }
end

local function stat_number(value)
    return tostring(tonumber(value) or 0)
end

local function last_run_line(vm)
    local last = vm.stats.last_run
    if type(last) ~= "table" then
        return "Last Run: none yet"
    end

    return string.format(
        "Last Run: %s %s | Score: %d | XP: %d | Perfect: %d/%d",
        (last.game or "?"):upper(),
        last.difficulty or "?",
        last.score or 0,
        last.xp or 0,
        last.perfect_rounds or 0,
        last.rounds or 0
    )
end

local function render_progress_bar(progress, width, filled_char, empty_char)
    filled_char = filled_char or "█"
    empty_char = empty_char or "░"
    width = width or 20
    progress = math.max(0, math.min(1, progress))
    local filled = math.floor(progress * width)
    return "[" .. string.rep(filled_char, filled) .. string.rep(empty_char, width - filled) .. "]"
end

-- ============================================================
-- DASHBOARD RENDERING
-- ============================================================

local function render_dashboard()
    if not (valid_buffer(state.buf) and valid_window(state.win)) then
        return
    end

    local vm = core()
    local selected = games[state.selected]
    local width = vim.api.nvim_win_get_width(state.win)
    local height = vim.api.nvim_win_get_height(state.win)
    local left_width = math.max(30, math.floor(width * 0.45))
    local right_width = math.max(22, width - left_width - 3)
    local rank = vm.get_rank()
    local next_rank = vm.get_next_rank()
    local progress = vm.rank_progress()
    local progress_bar = render_progress_bar(progress, 20)

    local lines = {}
    
    -- Header
    table.insert(lines, "╔══════════════════════════════════════════════════════════╗")
    table.insert(lines, "║     🎮 VimMaster V2 — Pure Practice Edition              ║")
    table.insert(lines, "╚══════════════════════════════════════════════════════════╝")
    table.insert(lines, "")
    
    -- Rank and progress
    table.insert(lines, string.format("  %s Rank: %s  |  XP: %d  |  %s",
        rank.icon, rank.name, vm.stats.xp, progress_bar))
    
    if next_rank then
        table.insert(lines, string.format("  Next: %s %s  |  %d XP needed  |  %d%% complete",
            next_rank.icon, next_rank.name,
            vm.xp_to_next_rank(),
            math.floor(progress * 100)))
    else
        table.insert(lines, string.format("  %s MAXIMUM RANK ACHIEVED!  🎉", rank.icon))
    end
    
    table.insert(lines, string.format("  Streak: %d🔥  |  Best: %d🔥  |  Wins: %d  |  Rounds: %d",
        vm.stats.current_streak, vm.stats.best_streak,
        vm.stats.total_wins, vm.stats.total_rounds))
    table.insert(lines, last_run_line(vm))
    table.insert(lines, "")
    
    -- Difficulty selector
    local diff_str = ""
    for i, d in ipairs(difficulties) do
        if i == state.difficulty then
            diff_str = diff_str .. string.format(" [%s %s] ", difficulty_icons[d], d)
        else
            diff_str = diff_str .. string.format("  %s %s  ", difficulty_icons[d], d)
        end
    end
    table.insert(lines, "  Difficulty: " .. diff_str .. "  (Tab to cycle)")
    table.insert(lines, "")
    table.insert(lines, "  " .. string.rep("─", width - 4))
    table.insert(lines, "")
    
    -- Column headers
    table.insert(lines, "  " .. fit("Games", left_width) .. " │ " .. fit("Details & Requirements", right_width))
    table.insert(lines, "  " .. string.rep("─", left_width) .. "─┼─" .. string.rep("─", right_width - 1))
    
    -- Game list
    for index, game in ipairs(games) do
        local stats = game_stats(game.id)
        local marker = index == state.selected and "▶" or " "
        local best = stats.highest_streak or stats.best_streak or 0
        local best_score = stats.best_score or 0
        local played = stats.played or 0
        
        local left = string.format("%s %s %-12s str:%3s scr:%4s pl:%3s",
            marker, game.icon, game.name,
            stat_number(best), stat_number(best_score), stat_number(played))
        
        if index == state.selected then
            table.insert(lines, "  " .. fit(left, left_width) .. " │ " .. fit(game.title, right_width))
            table.insert(lines, "  " .. fit("", left_width) .. " │ " .. fit("📝 " .. game.description, right_width))
            table.insert(lines, "  " .. fit("", left_width) .. " │ " .. fit("⌨️  Keys: " .. game.required_keys, right_width))
            table.insert(lines, "  " .. fit("", left_width) .. " │ " .. fit("🎯 " .. game.victory, right_width))
            table.insert(lines, "  " .. fit("", left_width) .. " │ " .. fit("📊 " .. game.difficulty_note, right_width))
        else
            table.insert(lines, "  " .. fit(left, left_width) .. " │ " .. fit("", right_width))
        end
    end
    
    -- Fill remaining space
    local current_lines = #lines
    while current_lines < height - 3 do
        table.insert(lines, "")
        current_lines = current_lines + 1
    end
    
    -- Footer
    table.insert(lines, "")
    table.insert(lines, "  " .. string.rep("─", width - 4))
    table.insert(lines, "  j/k: Navigate  |  Tab: Change Difficulty  |  Enter: Start Game")
    table.insert(lines, "  s: Stats  |  a: Achievements  |  q/Esc: Close")
    
    -- Write to buffer
    vim.bo[state.buf].modifiable = true
    vim.api.nvim_buf_set_lines(state.buf, 0, -1, false, lines)
    vim.bo[state.buf].modifiable = false
    
    -- Highlights
    vim.api.nvim_buf_clear_namespace(state.buf, state.ns, 0, -1)
    
    -- Title highlight
    vim.api.nvim_buf_add_highlight(state.buf, state.ns, "Title", 0, 0, -1)
    vim.api.nvim_buf_add_highlight(state.buf, state.ns, "Title", 1, 0, -1)
    vim.api.nvim_buf_add_highlight(state.buf, state.ns, "Title", 2, 0, -1)
    
    -- Rank highlight
    vim.api.nvim_buf_add_highlight(state.buf, state.ns, "Identifier", 4, 0, -1)
    vim.api.nvim_buf_add_highlight(state.buf, state.ns, "Identifier", 5, 0, -1)
    vim.api.nvim_buf_add_highlight(state.buf, state.ns, "Comment", 8, 0, -1)
    
    -- Selected game highlight
    local row = 15 -- Start row for game list (after header content)
    for index, _ in ipairs(games) do
        if index == state.selected then
            vim.api.nvim_buf_add_highlight(state.buf, state.ns, "IncSearch", row, 0, left_width + 2)
            for i = 0, 4 do
                if row + i < #lines then
                    vim.api.nvim_buf_add_highlight(state.buf, state.ns, "CursorLine", row + i, 0, -1)
                end
            end
            break
        end
        row = row + (index == state.selected and 5 or 1)
    end
end

-- ============================================================
-- STATISTICS RENDERING
-- ============================================================

local function render_stats()
    if not (valid_buffer(state.stats_buf) and valid_window(state.stats_win)) then
        return
    end

    local vm = core()
    local rank = vm.get_rank()
    local next_rank = vm.get_next_rank()
    local progress = vm.rank_progress()
    local progress_bar = render_progress_bar(progress, 25)
    
    local lines = {
        "╔══════════════════════════════════════════════════╗",
        "║          📊 VimMaster Statistics                 ║",
        "╚══════════════════════════════════════════════════╝",
        "",
        string.format("  %s Rank: %s  |  XP: %d", rank.icon, rank.name, vm.stats.xp),
        string.format("  Progress: %s  %d%%", progress_bar, math.floor(progress * 100)),
    }
    
    if next_rank then
        table.insert(lines, string.format("  Next: %s %s (%d XP needed)", next_rank.icon, next_rank.name, vm.xp_to_next_rank()))
    end
    
    table.insert(lines, "")
    table.insert(lines, "  ── Performance ─────────────────────────────────")
    table.insert(lines, string.format("  Current Streak: %d 🔥", vm.stats.current_streak))
    table.insert(lines, string.format("  Best Streak:    %d 🔥", vm.stats.best_streak))
    table.insert(lines, string.format("  Total Wins:     %d", vm.stats.total_wins))
    table.insert(lines, string.format("  Total Losses:   %d", vm.stats.total_losses))
    table.insert(lines, string.format("  Total Rounds:   %d", vm.stats.total_rounds))
    table.insert(lines, string.format("  Win Rate:       %.1f%%", vm.stats.total_rounds > 0 and (vm.stats.total_wins / vm.stats.total_rounds * 100) or 0))
    table.insert(lines, "")
    table.insert(lines, "  ── Totals ─────────────────────────────────────")
    table.insert(lines, string.format("  Keystrokes: %d", vm.stats.total_keystrokes))
    table.insert(lines, string.format("  Score:      %d", vm.stats.total_score or 0))
    table.insert(lines, string.format("  Time:       %s", vm.format_time(vm.stats.total_time)))
    table.insert(lines, "")
    table.insert(lines, "  ── Game Stats ─────────────────────────────────")
    
    for _, game in ipairs(games) do
        local stats = game_stats(game.id)
        table.insert(lines, string.format("  %s %-12s best: %3s  score: %5s  won: %3s/%3s  ★%d",
            game.icon, game.name,
            stat_number(stats.highest_streak or stats.best_streak),
            stat_number(stats.best_score),
            stat_number(stats.wins), stat_number(stats.played),
            stats.perfect_rounds or 0
        ))
    end
    
    table.insert(lines, "")
    table.insert(lines, last_run_line(vm))
    
    -- Fill remaining space
    local height = vim.api.nvim_win_get_height(state.stats_win)
    while #lines < height - 2 do
        table.insert(lines, "")
    end
    
    table.insert(lines, "")
    table.insert(lines, string.rep("─", 50))
    table.insert(lines, "  q/Esc: Close  |  a: Achievements")
    
    vim.bo[state.stats_buf].modifiable = true
    vim.api.nvim_buf_set_lines(state.stats_buf, 0, -1, false, lines)
    vim.bo[state.stats_buf].modifiable = false
    
    vim.api.nvim_buf_clear_namespace(state.stats_buf, state.ns, 0, -1)
    vim.api.nvim_buf_add_highlight(state.stats_buf, state.ns, "Title", 0, 0, -1)
    vim.api.nvim_buf_add_highlight(state.stats_buf, state.ns, "Title", 1, 0, -1)
    vim.api.nvim_buf_add_highlight(state.stats_buf, state.ns, "Title", 2, 0, -1)
    vim.api.nvim_buf_add_highlight(state.stats_buf, state.ns, "Identifier", 4, 0, -1)
end

-- ============================================================
-- ACHIEVEMENTS RENDERING
-- ============================================================

local function render_achievements()
    if not (valid_buffer(state.achievements_buf) and valid_window(state.achievements_win)) then
        return
    end

    local vm = core()
    local achievements = vm.achievements
    local unlocked = vm.achievements_unlocked or {}
    
    local lines = {
        "╔══════════════════════════════════════════════════╗",
        "║          🏆 VimMaster Achievements               ║",
        "╚══════════════════════════════════════════════════╝",
        "",
        string.format("  Unlocked: %d / %d", 
            vim.tbl_count(unlocked), 
            vim.tbl_count(achievements)),
        "",
        "  ── Achievement List ────────────────────────────",
        "",
    }
    
    -- Sort achievements: unlocked first, then by name
    local achievement_list = {}
    for id, ach in pairs(achievements) do
        achievement_list[#achievement_list + 1] = {
            id = id,
            name = ach.name,
            description = ach.description,
            icon = ach.icon,
            unlocked = unlocked[id] ~= nil,
            unlocked_time = unlocked[id],
        }
    end
    
    table.sort(achievement_list, function(a, b)
        if a.unlocked ~= b.unlocked then
            return a.unlocked
        end
        return a.name < b.name
    end)
    
    for _, ach in ipairs(achievement_list) do
        local status = ach.unlocked and "✅" or "🔒"
        local date_str = ""
        if ach.unlocked and ach.unlocked_time then
            date_str = " " .. os.date("%Y-%m-%d", ach.unlocked_time)
        end
        
        local line = string.format("  %s %s %-20s %s%s",
            status, ach.icon, ach.name, ach.description, date_str)
        table.insert(lines, line)
    end
    
    -- Fill remaining space
    local height = vim.api.nvim_win_get_height(state.achievements_win)
    while #lines < height - 2 do
        table.insert(lines, "")
    end
    
    table.insert(lines, "")
    table.insert(lines, string.rep("─", 50))
    table.insert(lines, "  q/Esc: Close  |  s: Stats")
    
    vim.bo[state.achievements_buf].modifiable = true
    vim.api.nvim_buf_set_lines(state.achievements_buf, 0, -1, false, lines)
    vim.bo[state.achievements_buf].modifiable = false
    
    vim.api.nvim_buf_clear_namespace(state.achievements_buf, state.ns, 0, -1)
    vim.api.nvim_buf_add_highlight(state.achievements_buf, state.ns, "Title", 0, 0, -1)
    vim.api.nvim_buf_add_highlight(state.achievements_buf, state.ns, "Title", 1, 0, -1)
    vim.api.nvim_buf_add_highlight(state.achievements_buf, state.ns, "Title", 2, 0, -1)
    
    -- Highlight unlocked achievements
    local row = 7 -- Start row for achievement list (after header content)
    for _, ach in ipairs(achievement_list) do
        if ach.unlocked then
            vim.api.nvim_buf_add_highlight(state.achievements_buf, state.ns, "MoreMsg", row, 0, -1)
        else
            vim.api.nvim_buf_add_highlight(state.achievements_buf, state.ns, "Comment", row, 0, -1)
        end
        row = row + 1
    end
end

-- ============================================================
-- KEYMAP HELPERS
-- ============================================================

local function map(buf, lhs, rhs)
    vim.keymap.set("n", lhs, rhs, { buffer = buf, silent = true, nowait = true })
end

local function select_next()
    state.selected = (state.selected % #games) + 1
    render_dashboard()
end

local function select_previous()
    state.selected = ((state.selected - 2) % #games) + 1
    render_dashboard()
end

local function cycle_difficulty()
    state.difficulty = (state.difficulty % #difficulties) + 1
    sync_config_difficulty()
    render_dashboard()
end

local function start_game()
    local selected = games[state.selected]
    local selected_difficulty = difficulty()
    
    close_dashboard()
    
    -- Small delay to let the UI close before starting
    vim.defer_fn(function()
        require("vimmaster.engine").start(selected.id, selected_difficulty)
    end, 50)
end

-- ============================================================
-- PUBLIC API
-- ============================================================

function M.show_stats()
    core().load_stats()

    if valid_window(state.stats_win) then
        vim.api.nvim_set_current_win(state.stats_win)
        render_stats()
        return
    end

    state.stats_buf = vim.api.nvim_create_buf(false, true)
    state.stats_win = centered_float(state.stats_buf, "📊 VimMaster Stats", 0.55, 0.75)
    set_buffer_options(state.stats_buf, "vimmaster-stats")

    map(state.stats_buf, "q", close_stats)
    map(state.stats_buf, "<Esc>", close_stats)
    map(state.stats_buf, "a", function()
        close_stats()
        M.show_achievements()
    end)

    render_stats()
end

function M.show_achievements()
    core().load_stats()

    if valid_window(state.achievements_win) then
        vim.api.nvim_set_current_win(state.achievements_win)
        render_achievements()
        return
    end

    state.achievements_buf = vim.api.nvim_create_buf(false, true)
    state.achievements_win = centered_float(state.achievements_buf, "🏆 VimMaster Achievements", 0.55, 0.75)
    set_buffer_options(state.achievements_buf, "vimmaster-achievements")

    map(state.achievements_buf, "q", close_achievements)
    map(state.achievements_buf, "<Esc>", close_achievements)
    map(state.achievements_buf, "s", function()
        close_achievements()
        M.show_stats()
    end)

    render_achievements()
end

function M.open()
    core().load_stats()

    if valid_window(state.win) then
        vim.api.nvim_set_current_win(state.win)
        render_dashboard()
        return
    end

    state.buf = vim.api.nvim_create_buf(false, true)
    state.win = centered_float(state.buf, "🎮 VimMaster Dashboard", 0.82, 0.85)
    set_buffer_options(state.buf, "vimmaster-dashboard")

    -- Set initial selection
    state.selected = math.max(1, math.min(state.selected or 1, #games))
    state.difficulty = 1
    for index, name in ipairs(difficulties) do
        if name == core().config.difficulty then
            state.difficulty = index
            break
        end
    end

    -- Keymaps
    map(state.buf, "j", select_next)
    map(state.buf, "k", select_previous)
    map(state.buf, "<Down>", select_next)
    map(state.buf, "<Up>", select_previous)
    map(state.buf, "<Tab>", cycle_difficulty)
    map(state.buf, "<CR>", start_game)
    map(state.buf, "<Space>", start_game)
    map(state.buf, "s", function()
        close_dashboard()
        M.show_stats()
    end)
    map(state.buf, "a", function()
        close_dashboard()
        M.show_achievements()
    end)
    map(state.buf, "q", close_dashboard)
    map(state.buf, "<Esc>", close_dashboard)
    
    -- Number keys for quick game selection
    for i = 1, math.min(9, #games) do
        map(state.buf, tostring(i), function()
            state.selected = i
            render_dashboard()
        end)
    end

    -- Resize autocmd
    vim.api.nvim_create_autocmd("VimResized", {
        buffer = state.buf,
        callback = function()
            if valid_window(state.win) then
                render_dashboard()
            end
        end,
    })

    render_dashboard()
end

-- ============================================================
-- DAILY CHALLENGE DISPLAY
-- ============================================================

function M.show_daily_challenge()
    local vm = core()
    local challenge = vm.get_daily_challenge()
    
    local buf = vim.api.nvim_create_buf(false, true)
    local win = centered_float(buf, "🌟 Daily Challenge", 0.5, 0.4)
    set_buffer_options(buf)
    
    local game_info = nil
    for _, g in ipairs(games) do
        if g.id == challenge.game then
            game_info = g
            break
        end
    end
    
    local lines = {
        "╔══════════════════════════════════════════════════╗",
        "║          🌟 Daily VimMaster Challenge            ║",
        "╚══════════════════════════════════════════════════╝",
        "",
        string.format("  Game: %s %s", game_info and game_info.icon or "🎮", challenge.game:upper()),
        string.format("  Difficulty: %s %s", difficulty_icons[challenge.difficulty] or "", challenge.difficulty),
        string.format("  Target Score: %d", challenge.target_score or 100),
        string.format("  Status: %s", challenge.completed and "✅ Completed!" or "⏳ Pending"),
        "",
        string.rep("─", 48),
        "",
        "  Enter: Start Challenge  |  q/Esc: Close",
    }
    
    vim.bo[buf].modifiable = true
    vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
    vim.bo[buf].modifiable = false
    
    map(buf, "<CR>", function()
        close_window(win)
        require("vimmaster.engine").start(challenge.game, challenge.difficulty)
    end)
    map(buf, "q", function() close_window(win) end)
    map(buf, "<Esc>", function() close_window(win) end)
end

return M