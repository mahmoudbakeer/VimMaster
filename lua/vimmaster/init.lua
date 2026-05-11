local M = {}

M._setup_called = false

M.config = {
    difficulty = "Easy",
    max_rounds = {
        Easy = 5,
        Medium = 10,
        Hard = 15,
    },
    animations = true,
    sound_effects = false,
    progress_tracking = true,
    daily_challenges = true,
    show_timer = true,
    show_hints = true,
}

M.ranks = {
    { name = "Peasant", xp = 0, icon = "🌱" },
    { name = "Apprentice", xp = 50, icon = "📖" },
    { name = "Adept", xp = 150, icon = "⚔️" },
    { name = "Warrior", xp = 350, icon = "🛡️" },
    { name = "Ronin", xp = 700, icon = "🎯" },
    { name = "Sensei", xp = 1200, icon = "👁️" },
    { name = "Shogun", xp = 2000, icon = "👑" },
    { name = "Legend", xp = 3500, icon = "🌟" },
    { name = "VimGod", xp = 5000, icon = "⚡" },
}

M.game_ids = {
    "kangaroo",
    "sniper",
    "surgeon",
    "ghost",
    "ninja",
    "ruler",
}

M.stats_file = vim.fn.stdpath("data") .. "/vimmaster_stats.json"

-- Achievement definitions
M.achievements = {
    first_win = { name = "First Blood", description = "Complete your first round", icon = "🎯" },
    perfect_round = { name = "Flawless", description = "Complete a perfect round", icon = "💎" },
    streak_5 = { name = "On Fire", description = "Achieve a 5-round streak", icon = "🔥" },
    streak_10 = { name = "Unstoppable", description = "Achieve a 10-round streak", icon = "⚡" },
    all_games = { name = "Master of All", description = "Play every game type", icon = "🌟" },
    hard_mode = { name = "Hardcore", description = "Complete a game on Hard difficulty", icon = "💀" },
    speed_demon = { name = "Speed Demon", description = "Complete a round under 2 seconds", icon = "💨" },
    keystroke_saver = { name = "Efficiency Expert", description = "Complete a round with minimum keystrokes", icon = "🎯" },
    total_100 = { name = "Centurion", description = "Complete 100 total rounds", icon = "💯" },
    xp_1000 = { name = "Veteran", description = "Earn 1000 total XP", icon = "⭐" },
    perfect_streak_3 = { name = "Triple Perfect", description = "Get 3 perfect rounds in a row", icon = "✨" },
    all_difficulties = { name = "Well-Rounded", description = "Complete games on all difficulties", icon = "🔄" },
    kangaroo_master = { name = "Kangaroo Master", description = "Complete 50 Kangaroo rounds", icon = "🦘" },
    sniper_master = { name = "Sniper Master", description = "Complete 50 Sniper rounds", icon = "🎯" },
    surgeon_master = { name = "Surgeon Master", description = "Complete 50 Surgeon rounds", icon = "🔧" },
    ghost_master = { name = "Ghost Master", description = "Complete 50 Ghost rounds", icon = "👻" },
    ninja_master = { name = "Ninja Master", description = "Complete 50 Ninja rounds", icon = "🥷" },
    ruler_master = { name = "Ruler Master", description = "Complete 50 Ruler rounds", icon = "📏" },
}

local function default_game_stats()
    return {
        played = 0,
        wins = 0,
        highest_streak = 0,
        best_streak = 0,
        best_score = 0,
        best_time = nil,
        perfect_rounds = 0,
        total_keystrokes = 0,
        best_by_difficulty = {
            Easy = 0,
            Medium = 0,
            Hard = 0,
        },
    }
end

local function default_stats()
    local games = {}
    for _, id in ipairs(M.game_ids) do
        games[id] = default_game_stats()
    end

    return {
        xp = 0,
        current_streak = 0,
        best_streak = 0,
        total_wins = 0,
        total_losses = 0,
        total_rounds = 0,
        total_keystrokes = 0,
        total_time = 0,
        total_score = 0,
        last_round = nil,
        last_run = nil,
        games = games,
        achievements = {},
        daily_challenges = {
            date = nil,
            game = nil,
            difficulty = nil,
            completed = false,
        },
        practice_history = {},
        perfect_chain = 0,
        difficulties_completed = {},
    }
end

M.stats = default_stats()
M.achievements_unlocked = {}

local function deepcopy(value)
    if type(value) ~= "table" then
        return value
    end
    local copy = {}
    for k, v in pairs(value) do
        copy[k] = deepcopy(v)
    end
    return copy
end

local function merge_defaults(saved, defaults)
    if type(saved) ~= "table" then
        return deepcopy(defaults)
    end
    local merged = deepcopy(defaults)
    for key, value in pairs(saved) do
        if type(value) == "table" and type(merged[key]) == "table" and not (getmetatable(value) or getmetatable(merged[key])) then
            merged[key] = merge_defaults(value, merged[key])
        else
            merged[key] = value
        end
    end
    return merged
end

local function normalize_game_id(game)
    if type(game) ~= "string" then
        return nil
    end
    return game:lower():gsub("%s+", "_")
end

local function ensure_data_dir()
    local data_dir = vim.fn.stdpath("data")
    if vim.fn.isdirectory(data_dir) == 0 then
        vim.fn.mkdir(data_dir, "p")
    end
end

function M.get_rank(xp)
    xp = xp or M.stats.xp or 0
    local rank = M.ranks[1]
    for _, candidate in ipairs(M.ranks) do
        if xp >= candidate.xp then
            rank = candidate
        else
            break
        end
    end
    return rank
end

function M.get_next_rank(xp)
    xp = xp or M.stats.xp or 0
    for _, rank in ipairs(M.ranks) do
        if xp < rank.xp then
            return rank
        end
    end
    return nil
end

function M.xp_to_next_rank(xp)
    xp = xp or M.stats.xp or 0
    local next_rank = M.get_next_rank(xp)
    if not next_rank then
        return 0
    end
    return math.max(0, next_rank.xp - xp)
end

function M.rank_progress(xp)
    xp = xp or M.stats.xp or 0
    local current = M.get_rank(xp)
    local next_rank = M.get_next_rank(xp)
    if not next_rank then
        return 1
    end
    local span = next_rank.xp - current.xp
    if span <= 0 then
        return 1
    end
    return math.max(0, math.min(1, (xp - current.xp) / span))
end

function M.check_achievement(achievement_id)
    if not M.achievements[achievement_id] then
        return false
    end
    if M.achievements_unlocked[achievement_id] then
        return false
    end
    M.achievements_unlocked[achievement_id] = os.time()
    M.stats.achievements = M.stats.achievements or {}
    M.stats.achievements[achievement_id] = M.achievements_unlocked[achievement_id]
    M.save_stats()
    
    local ach = M.achievements[achievement_id]
    local msg = string.format("%s Achievement Unlocked: %s - %s", ach.icon, ach.name, ach.description)
    vim.schedule(function()
        vim.notify(msg, vim.log.levels.INFO, { title = "VimMaster" })
    end)
    return true
end

function M.save_stats()
    ensure_data_dir()
    local ok, encoded = pcall(vim.fn.json_encode, M.stats)
    if not ok then
        vim.notify("[VimMaster] Failed to encode stats: " .. tostring(encoded), vim.log.levels.ERROR)
        return false
    end
    local file, err = io.open(M.stats_file, "w")
    if not file then
        vim.notify("[VimMaster] Failed to save stats: " .. tostring(err), vim.log.levels.ERROR)
        return false
    end
    file:write(encoded)
    file:close()
    return true
end

function M.load_stats()
    ensure_data_dir()
    local file = io.open(M.stats_file, "r")
    if not file then
        M.stats = default_stats()
        M.save_stats()
        M.achievements_unlocked = {}
        return M.stats
    end
    local content = file:read("*a")
    file:close()
    if not content or content == "" then
        M.stats = default_stats()
        M.save_stats()
        M.achievements_unlocked = {}
        return M.stats
    end
    local ok, decoded = pcall(vim.fn.json_decode, content)
    if not ok or type(decoded) ~= "table" then
        M.stats = default_stats()
        M.save_stats()
        M.achievements_unlocked = {}
        return M.stats
    end
    M.stats = merge_defaults(decoded, default_stats())
    M.achievements_unlocked = M.stats.achievements or {}
    
    -- Fix up game stats
    for _, id in ipairs(M.game_ids) do
        local game = M.stats.games[id]
        if game then
            game.highest_streak = math.max(game.highest_streak or 0, game.best_streak or 0)
            game.best_streak = game.highest_streak
        end
    end
    
    return M.stats
end

function M.award_xp(streak, amount)
    streak = streak or M.stats.current_streak or 0
    local earned = amount or 5
    
    -- Streak bonus
    if streak > 0 and streak % 5 == 0 then
        earned = earned + 10
    end
    
    -- Perfect chain bonus
    if M.stats.perfect_chain and M.stats.perfect_chain >= 3 then
        earned = earned + 5
    end
    
    M.stats.xp = (M.stats.xp or 0) + earned
    
    -- Check XP achievements
    if M.stats.xp >= 1000 then
        M.check_achievement("xp_1000")
    end
    
    return earned
end

function M.record_win(game, keystrokes, elapsed, result)
    local id = normalize_game_id(game)
    if not id or not M.stats.games[id] then
        return nil
    end
    
    local game_stats = M.stats.games[id]
    result = result or {}
    local score = result.score or 0
    local difficulty = result.difficulty or "Easy"

    M.stats.current_streak = (M.stats.current_streak or 0) + 1
    M.stats.best_streak = math.max(M.stats.best_streak or 0, M.stats.current_streak)
    M.stats.total_wins = (M.stats.total_wins or 0) + 1
    M.stats.total_rounds = (M.stats.total_rounds or 0) + 1
    M.stats.total_keystrokes = (M.stats.total_keystrokes or 0) + (keystrokes or 0)
    M.stats.total_time = (M.stats.total_time or 0) + (elapsed or 0)
    M.stats.total_score = (M.stats.total_score or 0) + score

    -- Update game stats
    game_stats.played = (game_stats.played or 0) + 1
    game_stats.wins = (game_stats.wins or 0) + 1
    game_stats.highest_streak = math.max(game_stats.highest_streak or 0, M.stats.current_streak)
    game_stats.best_streak = game_stats.highest_streak
    game_stats.best_score = math.max(game_stats.best_score or 0, score)
    game_stats.total_keystrokes = (game_stats.total_keystrokes or 0) + (keystrokes or 0)
    
    if not game_stats.best_time or elapsed < game_stats.best_time then
        game_stats.best_time = elapsed
    end
    
    if result.perfect then
        game_stats.perfect_rounds = (game_stats.perfect_rounds or 0) + 1
        M.stats.perfect_chain = (M.stats.perfect_chain or 0) + 1
    else
        M.stats.perfect_chain = 0
    end
    
    game_stats.best_by_difficulty = game_stats.best_by_difficulty or { Easy = 0, Medium = 0, Hard = 0 }
    game_stats.best_by_difficulty[difficulty] = math.max(game_stats.best_by_difficulty[difficulty] or 0, score)

    -- Track difficulties completed
    M.stats.difficulties_completed = M.stats.difficulties_completed or {}
    M.stats.difficulties_completed[difficulty] = true

    local earned = M.award_xp(M.stats.current_streak, result.xp)
    M.stats.last_round = {
        game = id,
        difficulty = difficulty,
        score = score,
        grade = result.grade,
        xp = earned,
        keys = keystrokes or 0,
        elapsed = elapsed or 0,
        feedback = result.feedback,
        perfect = result.perfect,
    }
    
    -- Check achievements
    if M.stats.total_rounds == 1 then
        M.check_achievement("first_win")
    end
    if result.perfect then
        M.check_achievement("perfect_round")
    end
    if M.stats.current_streak >= 5 then
        M.check_achievement("streak_5")
    end
    if M.stats.current_streak >= 10 then
        M.check_achievement("streak_10")
    end
    if elapsed and elapsed < 2 then
        M.check_achievement("speed_demon")
    end
    if M.stats.total_rounds >= 100 then
        M.check_achievement("total_100")
    end
    if difficulty == "Hard" then
        M.check_achievement("hard_mode")
    end
    if M.stats.perfect_chain >= 3 then
        M.check_achievement("perfect_streak_3")
    end
    
    -- Check all difficulties
    if M.stats.difficulties_completed["Easy"] and M.stats.difficulties_completed["Medium"] and M.stats.difficulties_completed["Hard"] then
        M.check_achievement("all_difficulties")
    end
    
    -- Check game-specific master achievements
    if game_stats.played and game_stats.played >= 50 then
        local master_key = id .. "_master"
        M.check_achievement(master_key)
    end
    
    -- Check all games played
    local all_played = true
    for _, gid in ipairs(M.game_ids) do
        if not M.stats.games[gid] or (M.stats.games[gid].played or 0) == 0 then
            all_played = false
            break
        end
    end
    if all_played then
        M.check_achievement("all_games")
    end
    
    M.save_stats()
    
    return {
        xp = earned,
        total_xp = M.stats.xp,
        streak = M.stats.current_streak,
        rank = M.get_rank(),
        next_rank = M.get_next_rank(),
    }
end

function M.record_run_summary(summary)
    M.stats.last_run = summary
    M.stats.practice_history = M.stats.practice_history or {}
    table.insert(M.stats.practice_history, {
        timestamp = os.time(),
        game = summary.game,
        difficulty = summary.difficulty,
        score = summary.score,
        rounds = summary.rounds,
        perfect_rounds = summary.perfect_rounds,
    })
    -- Keep only last 100 entries
    while #M.stats.practice_history > 100 do
        table.remove(M.stats.practice_history, 1)
    end
    M.save_stats()
end

function M.record_loss(game, keystrokes, elapsed)
    local id = normalize_game_id(game)
    if not id then
        return
    end
    
    local game_stats = M.stats.games[id]

    M.stats.current_streak = 0
    M.stats.perfect_chain = 0
    M.stats.total_losses = (M.stats.total_losses or 0) + 1
    M.stats.total_rounds = (M.stats.total_rounds or 0) + 1
    M.stats.total_keystrokes = (M.stats.total_keystrokes or 0) + (keystrokes or 0)
    M.stats.total_time = (M.stats.total_time or 0) + (elapsed or 0)

    if game_stats then
        game_stats.played = (game_stats.played or 0) + 1
    end

    M.save_stats()
end

function M.reset_stats()
    M.stats = default_stats()
    M.achievements_unlocked = {}
    M.save_stats()
    vim.notify("[VimMaster] All stats have been reset.", vim.log.levels.INFO)
end

function M.format_time(seconds)
    seconds = tonumber(seconds) or 0
    if seconds < 60 then
        return string.format("%.1fs", seconds)
    end
    local minutes = math.floor(seconds / 60)
    local secs = math.floor(seconds % 60)
    if minutes < 60 then
        return string.format("%dm %02ds", minutes, secs)
    end
    local hours = math.floor(minutes / 60)
    minutes = minutes % 60
    return string.format("%dh %02dm", hours, minutes)
end

function M.get_daily_challenge()
    local today = os.date("%Y-%m-%d")
    local challenges = M.stats.daily_challenges or {}
    
    if challenges.date == today then
        return challenges
    end
    
    -- Generate new daily challenge
    math.randomseed(os.time())
    local game = M.game_ids[math.random(#M.game_ids)]
    local difficulties = { "Easy", "Medium", "Hard" }
    local difficulty = difficulties[math.random(3)]
    
    challenges = {
        date = today,
        game = game,
        difficulty = difficulty,
        completed = false,
        target_score = math.random(80, 100) * (difficulty == "Hard" and 2 or difficulty == "Medium" and 1.5 or 1),
    }
    
    M.stats.daily_challenges = challenges
    M.save_stats()
    
    return challenges
end

function M.complete_daily_challenge()
    local challenges = M.stats.daily_challenges or {}
    if challenges.date == os.date("%Y-%m-%d") and not challenges.completed then
        challenges.completed = true
        M.stats.daily_challenges = challenges
        M.stats.xp = (M.stats.xp or 0) + 25
        M.save_stats()
        vim.notify("🌟 Daily challenge completed! +25 XP bonus!", vim.log.levels.INFO)
    end
end

function M.setup(opts)
    M._setup_called = true
    opts = opts or {}

    if opts.difficulty then
        M.config.difficulty = opts.difficulty
    end
    if type(opts.max_rounds) == "table" then
        for difficulty, rounds in pairs(opts.max_rounds) do
            if M.config.max_rounds[difficulty] and type(rounds) == "number" then
                M.config.max_rounds[difficulty] = rounds
            end
        end
    end
    if opts.animations ~= nil then
        M.config.animations = opts.animations
    end
    if opts.sound_effects ~= nil then
        M.config.sound_effects = opts.sound_effects
    end
    if opts.show_timer ~= nil then
        M.config.show_timer = opts.show_timer
    end
    if opts.show_hints ~= nil then
        M.config.show_hints = opts.show_hints
    end

    M.load_stats()

    vim.api.nvim_create_user_command("VimMaster", function()
        require("vimmaster.ui").open()
    end, {})

    vim.api.nvim_create_user_command("VimMasterStats", function()
        require("vimmaster.ui").show_stats()
    end, {})

    vim.api.nvim_create_user_command("VimMasterReset", function()
        M.reset_stats()
    end, {})
    
    vim.api.nvim_create_user_command("VimMasterAchievements", function()
        require("vimmaster.ui").show_achievements()
    end, {})
    
    vim.api.nvim_create_user_command("VimMasterDaily", function()
        local challenge = M.get_daily_challenge()
        require("vimmaster.engine").start(challenge.game, challenge.difficulty)
    end, {})
end

return M