local M = {}

local session = nil

local function uv_now()
    local uv = vim.uv or vim.loop
    return uv.hrtime()
end

local function elapsed_seconds(start_time)
    return (uv_now() - start_time) / 1e9
end

local function time_limit_for(difficulty)
    return ({ Easy = 14, Medium = 9, Hard = 5 })[difficulty] or 9
end

local function set_modifiable(buf, value)
    if vim.api.nvim_buf_is_valid(buf) then
        vim.bo[buf].modifiable = value
    end
end

local function create_arena()
    local buf = vim.api.nvim_create_buf(false, true)
    vim.bo[buf].buftype = "nofile"
    vim.bo[buf].bufhidden = "wipe"
    vim.bo[buf].swapfile = false
    vim.bo[buf].filetype = "vimmaster-arena"
    vim.bo[buf].modifiable = true
    vim.bo[buf].undolevels = -1

    local width = math.max(70, math.floor(vim.o.columns * 0.86))
    local height = math.max(24, math.floor(vim.o.lines * 0.86))
    width = math.min(width, vim.o.columns - 4)
    height = math.min(height, vim.o.lines - 4)

    local win = vim.api.nvim_open_win(buf, true, {
        relative = "editor",
        row = math.floor((vim.o.lines - height) / 2),
        col = math.floor((vim.o.columns - width) / 2),
        width = width,
        height = height,
        style = "minimal",
        border = "rounded",
        title = " 🎮 VimMaster Arena ",
        title_pos = "center",
    })

    vim.wo[win].number = true
    vim.wo[win].relativenumber = true
    vim.wo[win].cursorline = true
    vim.wo[win].wrap = false
    vim.wo[win].cursorcolumn = false
    vim.wo[win].colorcolumn = ""
    vim.wo[win].signcolumn = "no"
    vim.wo[win].foldcolumn = "0"

    return buf, win
end

local function clear_flash()
    if session and vim.api.nvim_buf_is_valid(session.buf) then
        vim.api.nvim_buf_clear_namespace(session.buf, session.ns, 0, 1)
    end
end

local function flash(message, hl, duration)
    if not session or not vim.api.nvim_buf_is_valid(session.buf) then
        return
    end

    vim.api.nvim_buf_set_extmark(session.buf, session.ns, 0, 0, {
        virt_lines = { { { " " .. message .. " ", hl or "WarningMsg" } } },
        virt_lines_above = true,
        priority = 400,
    })

    if duration and duration > 0 then
        vim.defer_fn(function()
            clear_flash()
        end, duration)
    end
end

local function render_hud()
    if not session or not vim.api.nvim_buf_is_valid(session.buf) then
        return
    end

    local buf = session.buf
    local line = math.max(0, vim.api.nvim_buf_line_count(buf) - 1)
    local game_name = session.game:upper()
    local goal = session.round_state and session.round_state.persistent_goal
    local remaining = math.max(0, session.time_limit - elapsed_seconds(session.round_started_at))
    
    -- Color-coded time warning
    local time_color = "StatusLine"
    if remaining < 3 then
        time_color = "ErrorMsg"
    elseif remaining < 5 then
        time_color = "WarningMsg"
    end
    
    local hud = string.format(
        " [%s] [%s] | Round: %d/%d | Streak: %d🔥 | Keys: %d/%d | Blocks: %d | ⏱ %.1fs ",
        session.difficulty,
        game_name,
        session.round,
        session.max_rounds,
        session.streak,
        session.round_keys,
        session.total_keys,
        session.blocked_attempts,
        remaining
    )

    if goal then
        hud = hud .. "| 🎯 " .. goal
    end

    -- Set winbar
    if session.win and vim.api.nvim_win_is_valid(session.win) then
        pcall(function()
            local winbar = string.format(
                " VimMaster | %s | %s | Round %d/%d | Streak: %d",
                session.difficulty,
                game_name,
                session.round,
                session.max_rounds,
                session.streak
            )
            if goal then
                winbar = winbar .. " | " .. goal
            end
            vim.wo[session.win].winbar = winbar
        end)
    end

    -- Show HUD
    pcall(function()
        vim.api.nvim_buf_set_extmark(buf, session.hud_ns, line, 0, {
            virt_text = { { hud, time_color } },
            virt_text_pos = "overlay",
            priority = 300,
        })
    end)
end

local function schedule_timer(round_id)
    vim.defer_fn(function()
        if not session or session.round_id ~= round_id or not vim.api.nvim_buf_is_valid(session.buf) then
            return
        end

        local remaining = session.time_limit - elapsed_seconds(session.round_started_at)
        if remaining <= 0 then
            M.fail_round("TIMEOUT")
            return
        end

        render_hud()
        
        -- Flash warning when time is low
        if remaining < 5 and remaining > 0 then
            flash(string.format("⚠️  %.1fs remaining!", remaining), "WarningMsg", 500)
        end
        
        schedule_timer(round_id)
    end, 250)
end

local function attach_key_counter()
    local ns = vim.api.nvim_create_namespace("vimmaster-on-key")
    vim.on_key(function(key)
        if not session or not vim.api.nvim_buf_is_valid(session.buf) then
            return
        end

        if vim.api.nvim_get_current_buf() ~= session.buf then
            return
        end

        if key and key ~= "" and key:byte() ~= 27 then -- Don't count Escape
            session.round_keys = session.round_keys + 1
            session.total_keys = session.total_keys + 1
            vim.schedule(render_hud)
        end
    end, ns)

    return ns
end

local function detach_key_counter()
    if session and session.key_ns then
        pcall(vim.on_key, nil, session.key_ns)
        session.key_ns = nil
    end
end

local function map_end_screen_keys()
    local game = session.game
    local difficulty = session.difficulty

    vim.keymap.set("n", "r", function()
        M.stop(true)
        M.start(game, difficulty)
    end, { buffer = session.buf, silent = true, nowait = true })

    vim.keymap.set("n", "m", function()
        M.stop(true)
        require("vimmaster.ui").open()
    end, { buffer = session.buf, silent = true, nowait = true })

    vim.keymap.set("n", "q", function()
        M.stop(true)
    end, { buffer = session.buf, silent = true, nowait = true })

    vim.keymap.set("n", "<Esc>", function()
        M.stop(true)
        require("vimmaster.ui").open()
    end, { buffer = session.buf, silent = true, nowait = true })
    
    vim.keymap.set("n", "s", function()
        M.stop(true)
        require("vimmaster.ui").show_stats()
    end, { buffer = session.buf, silent = true, nowait = true })
end

local function show_completion_screen()
    if not session or not vim.api.nvim_buf_is_valid(session.buf) then
        return
    end

    detach_key_counter()
    
    -- Clear autocmds safely
    if session.augroup then
        pcall(vim.api.nvim_del_augroup_by_id, session.augroup)
        session.augroup = nil
    end
    
    vim.api.nvim_buf_clear_namespace(session.buf, session.ns, 0, -1)
    vim.api.nvim_buf_clear_namespace(session.buf, session.hud_ns, 0, -1)

    local vm = require("vimmaster.init")
    local rank = vm.get_rank()
    local next_rank = vm.get_next_rank()
    
    local grade_icon = session.failed and "💀" or "🏆"
    local title = session.failed and "Mission Failed" or "Mission Complete!"
    
    local lines = {
        string.format("  %s VimMaster %s  ", grade_icon, title),
        "",
        string.format("  🎮 Game:     %s", session.game:upper()),
        string.format("  📊 Difficulty: %s", session.difficulty),
        string.format("  🔄 Rounds:    %d/%d", session.max_rounds, session.max_rounds),
        string.format("  🔥 Streak:    %d", session.streak),
        string.format("  ⌨️  Total Keys: %d", session.total_keys),
        string.format("  ⭐ Total Score: %d", session.session_score),
        string.format("  💎 Perfect:    %d", session.perfect_rounds),
        string.format("  ✨ XP Earned:  %d", session.session_xp),
        "",
        string.format("  %s %s", rank.icon, rank.name),
    }
    
    if next_rank then
        local progress = math.floor(vm.rank_progress() * 100)
        local bar_width = 30
        local filled = math.floor(progress / 100 * bar_width)
        local bar = "[" .. string.rep("█", filled) .. string.rep("░", bar_width - filled) .. "]"
        table.insert(lines, string.format("  Progress: %s %d%% to %s %s", bar, progress, next_rank.icon, next_rank.name))
        table.insert(lines, string.format("  XP needed: %d", vm.xp_to_next_rank()))
    end
    
    table.insert(lines, "")
    table.insert(lines, "  " .. (session.previous_feedback or "Practice complete."))
    table.insert(lines, "")
    
    -- Round results summary
    if session.round_results and #session.round_results > 0 then
        table.insert(lines, "  📋 Round Results:")
        table.insert(lines, "  " .. string.rep("─", 50))
        for i, result in ipairs(session.round_results) do
            local icon = result.perfect and "💎" or (result.grade == "F" and "❌" or "✅")
            local grade_str = result.grade or "F"
            table.insert(lines, string.format("  %s Round %2d: %s | Score: %3d | Keys: %2d | %s",
                icon, i, grade_str, result.score or 0, result.keys or 0, result.feedback or ""))
        end
        table.insert(lines, "  " .. string.rep("─", 50))
        table.insert(lines, "")
    end
    
    table.insert(lines, "  🎯 Choose your next move:")
    table.insert(lines, "")
    table.insert(lines, "  r - Replay this game")
    table.insert(lines, "  m - Return to menu")
    table.insert(lines, "  s - View stats")
    table.insert(lines, "  q - Quit VimMaster")
    table.insert(lines, "")
    table.insert(lines, "  <Esc> also returns to menu.")

    set_modifiable(session.buf, true)
    vim.api.nvim_buf_set_lines(session.buf, 0, -1, false, lines)
    set_modifiable(session.buf, false)

    if vim.api.nvim_win_is_valid(session.win) then
        vim.api.nvim_win_set_cursor(session.win, { 5, 0 })
        pcall(function()
            vim.wo[session.win].winbar = " VimMaster - " .. title
        end)
    end

    map_end_screen_keys()
    
    -- Check daily challenge completion
    local vm = require("vimmaster.init")
    if not session.failed then
        vm.complete_daily_challenge()
    end
end

local function map_exit_keys(buf)
    local function back_to_menu()
        M.stop(true)
        require("vimmaster.ui").open()
    end

    vim.keymap.set("n", "<Esc>", back_to_menu, { buffer = buf, silent = true, nowait = true })
    vim.keymap.set("n", "q", back_to_menu, { buffer = buf, silent = true, nowait = true })
    vim.keymap.set("n", "m", back_to_menu, { buffer = buf, silent = true, nowait = true })
end

local function write_round()
    if not session or not vim.api.nvim_buf_is_valid(session.buf) then
        return
    end

    local games = require("vimmaster.games")
    local scoring = require("vimmaster.scoring")
    
    session.round_keys = 0
    session.blocked_attempts = 0
    session.round_started_at = uv_now()
    session.round_id = session.round_id + 1

    local state = games.spawn(session.game, session.difficulty, {
        adaptive_level = scoring.adaptive_level(session.perfect_chain, session.blocked_chain),
        previous_feedback = session.previous_feedback,
        round_number = session.round,
    })
    
    if not state or not state.lines then
        flash("⚠️  Failed to generate round. Please try again.", "ErrorMsg", 3000)
        return
    end
    
    session.round_state = state

    -- Clear and write buffer
    set_modifiable(session.buf, true)
    vim.api.nvim_buf_clear_namespace(session.buf, session.ns, 0, -1)
    vim.api.nvim_buf_clear_namespace(session.buf, session.hud_ns, 0, -1)
    vim.api.nvim_buf_set_lines(session.buf, 0, -1, false, state.lines)
    
    -- Add trailing empty line for HUD
    vim.api.nvim_buf_set_lines(session.buf, -1, -1, false, { "" })
    
    -- Set up blockers
    local flash_fn = function(message)
        session.blocked_attempts = session.blocked_attempts + 1
        flash(message, "WarningMsg", 1500)
        render_hud()
    end
    
    games.setup_blockers(session.game, session.buf, session.ns, state, flash_fn)
    set_modifiable(session.buf, state.editable == true)

    -- Set cursor position
    if vim.api.nvim_win_is_valid(session.win) then
        local cursor_row = (state.cursor_row or 0) + 1
        local cursor_col = state.cursor_col or 0
        pcall(vim.api.nvim_win_set_cursor, session.win, { cursor_row, cursor_col })
    end

    render_hud()
    schedule_timer(session.round_id)
    
    -- Flash round start message
    local round_msg = string.format("Round %d/%d - %s", session.round, session.max_rounds, state.objective or "")
    flash(round_msg, "MoreMsg", 2000)
end

local function setup_victory_autocmd()
    if not session or not vim.api.nvim_buf_is_valid(session.buf) then
        return
    end
    
    local games = require("vimmaster.games")
    local event = games.get_victory_event(session.game)

    if session.augroup then
        pcall(vim.api.nvim_del_augroup_by_id, session.augroup)
        session.augroup = nil
    end
    
    session.augroup = vim.api.nvim_create_augroup("VimMasterArena_" .. session.round_id, { clear = true })

    vim.api.nvim_create_autocmd(event, {
        group = session.augroup,
        buffer = session.buf,
        callback = function()
            if session and session.round_state then
                local games = require("vimmaster.games")
                if games.check_victory(session.game, session.buf, session.round_state) then
                    M.complete_round()
                end
            end
        end,
    })

    vim.api.nvim_create_autocmd("BufWipeout", {
        group = session.augroup,
        buffer = session.buf,
        callback = function()
            if session then
                M.stop(true)
            end
        end,
    })
end

local function next_round()
    clear_flash()
    write_round()
    setup_victory_autocmd()
end

-- Public API

function M.start(game, difficulty)
    if session then
        M.stop(true)
    end

    local config = require("vimmaster.init").config
    difficulty = difficulty or config.difficulty or "Easy"
    
    -- Validate difficulty
    local valid_difficulties = { Easy = true, Medium = true, Hard = true }
    if not valid_difficulties[difficulty] then
        difficulty = "Easy"
    end
    
    local max_rounds = (config.max_rounds and config.max_rounds[difficulty]) 
        or ({ Easy = 5, Medium = 10, Hard = 15 })[difficulty] 
        or 5

    local buf, win = create_arena()
    if not buf or not win then
        vim.notify("[VimMaster] Failed to create arena.", vim.log.levels.ERROR)
        return
    end

    session = {
        buf = buf,
        win = win,
        game = game,
        difficulty = difficulty,
        max_rounds = max_rounds,
        round = 1,
        streak = 0,
        round_keys = 0,
        total_keys = 0,
        blocked_attempts = 0,
        time_limit = time_limit_for(difficulty),
        round_id = 0,
        session_score = 0,
        session_xp = 0,
        perfect_rounds = 0,
        perfect_chain = 0,
        blocked_chain = 0,
        previous_feedback = nil,
        round_results = {},
        round_started_at = uv_now(),
        failed = false,
        ns = vim.api.nvim_create_namespace("vimmaster-engine"),
        hud_ns = vim.api.nvim_create_namespace("vimmaster-hud"),
        augroup = nil,
    }

    map_exit_keys(buf)
    session.key_ns = attach_key_counter()
    
    vim.notify(string.format("[VimMaster] Starting %s on %s (%d rounds)", game:upper(), difficulty, max_rounds), vim.log.levels.INFO)
    
    next_round()
end

function M.complete_round()
    if not session then
        return
    end

    local vm = require("vimmaster.init")
    local scoring = require("vimmaster.scoring")
    local elapsed = elapsed_seconds(session.round_started_at)
    local next_streak = session.streak + 1
    
    local result = scoring.score_round({
        game = session.game,
        difficulty = session.difficulty,
        keys = session.round_keys,
        elapsed = elapsed,
        blocked = session.blocked_attempts,
        streak = next_streak,
    })
    result.difficulty = session.difficulty

    session.streak = session.streak + 1
    session.session_score = session.session_score + result.score
    session.session_xp = session.session_xp + result.xp
    session.previous_feedback = result.label
    session.round_results[#session.round_results + 1] = result

    if result.perfect then
        session.perfect_rounds = session.perfect_rounds + 1
        session.perfect_chain = session.perfect_chain + 1
    else
        session.perfect_chain = 0
    end

    if session.blocked_attempts > 0 then
        session.blocked_chain = session.blocked_chain + 1
    else
        session.blocked_chain = 0
    end

    vm.record_win(session.game, session.round_keys, elapsed, result)

    -- Flash success with grade
    local grade_icons = { S = "🌟", A = "⭐", B = "✅", C = "👍", D = "📝" }
    local grade_icon = grade_icons[result.grade] or "✅"
    flash(string.format("%s %s", grade_icon, result.label), result.perfect and "MoreMsg" or "Normal", 2000)

    if session.round >= session.max_rounds then
        vim.defer_fn(function()
            flash("🏆 VICTORY! Mission complete.", "MoreMsg", 3000)
            vm.record_run_summary({
                game = session.game,
                difficulty = session.difficulty,
                rounds = session.max_rounds,
                score = session.session_score,
                xp = session.session_xp,
                keys = session.total_keys,
                perfect_rounds = session.perfect_rounds,
                feedback = session.previous_feedback,
            })
            show_completion_screen()
        end, 500)
        return
    end

    vim.defer_fn(function()
        session.round = session.round + 1
        next_round()
    end, 500)
end

function M.fail_round(reason)
    if not session then
        return
    end

    local vm = require("vimmaster.init")
    local elapsed = elapsed_seconds(session.round_started_at)
    local label = reason == "TIMEOUT" 
        and "⏰ TIMEOUT | Round failed | Move faster next round" 
        or "❌ FAILED | Round skipped"
    
    -- Check if it's a blocked attempt failure
    if reason == "BLOCKED" then
        label = "🚫 BLOCKED | Too many blocked attempts | Round skipped"
    end

    session.previous_feedback = label
    session.round_results[#session.round_results + 1] = {
        score = 0,
        xp = 0,
        grade = "F",
        perfect = false,
        keys = session.round_keys,
        elapsed = elapsed,
        blocked = session.blocked_attempts,
        feedback = label,
        label = label,
        difficulty = session.difficulty,
    }
    session.streak = 0
    session.perfect_chain = 0
    session.blocked_chain = session.blocked_chain + 1
    session.failed = true

    vm.record_loss(session.game, session.round_keys, elapsed)

    flash(label, "WarningMsg", 3000)

    if session.round >= session.max_rounds then
        vim.defer_fn(function()
            vm.record_run_summary({
                game = session.game,
                difficulty = session.difficulty,
                rounds = session.max_rounds,
                score = session.session_score,
                xp = session.session_xp,
                keys = session.total_keys,
                perfect_rounds = session.perfect_rounds,
                feedback = session.previous_feedback,
            })
            show_completion_screen()
        end, 1000)
        return
    end

    vim.defer_fn(function()
        session.round = session.round + 1
        next_round()
    end, 1000)
end

function M.stop(silent)
    if not session then
        return
    end

    local old = session
    session = nil

    -- Detach key counter first
    if old.key_ns then
        pcall(vim.on_key, nil, old.key_ns)
        old.key_ns = nil
    end

    -- Clear augroup
    if old.augroup then
        pcall(vim.api.nvim_del_augroup_by_id, old.augroup)
        old.augroup = nil
    end

    -- Close window
    if old.win and vim.api.nvim_win_is_valid(old.win) then
        pcall(vim.api.nvim_win_close, old.win, true)
    end

    -- Delete buffer
    if old.buf and vim.api.nvim_buf_is_valid(old.buf) then
        pcall(vim.api.nvim_buf_delete, old.buf, { force = true })
    end

    if not silent then
        vim.schedule(function()
            vim.notify("[VimMaster] Practice stopped.", vim.log.levels.INFO, { title = "VimMaster" })
        end)
    end
end

function M.is_active()
    return session ~= nil
end

function M.get_session()
    return session
end

return M