local M = {}

-- Difficulty multipliers
local difficulty_multiplier = {
    Easy = 1.0,
    Medium = 1.5,
    Hard = 2.5,
}

-- Par values for each game (expected keys and time for a perfect round)
local par = {
    kangaroo = { keys = 3, time = 3.5 },
    sniper = { keys = 5, time = 4.5 },
    surgeon = { keys = 8, time = 8.0 },
    ghost = { keys = 4, time = 5.0 },
    ninja = { keys = 6, time = 6.0 },
    ruler = { keys = 7, time = 7.0 },
}

-- Grade thresholds
local grade_thresholds = {
    { grade = "S", min = 95, icon = "🌟", color = "MoreMsg" },
    { grade = "A", min = 85, icon = "⭐", color = "MoreMsg" },
    { grade = "B", min = 70, icon = "✅", color = "Normal" },
    { grade = "C", min = 55, icon = "👍", color = "Normal" },
    { grade = "D", min = 40, icon = "📝", color = "Comment" },
    { grade = "F", min = 0,  icon = "❌", color = "WarningMsg" },
}

local function clamp(value, min, max)
    return math.max(min, math.min(max, value))
end

local function grade(score)
    for _, threshold in ipairs(grade_thresholds) do
        if score >= threshold.min then
            return threshold.grade, threshold.icon
        end
    end
    return "F", "❌"
end

local function get_grade_info(score)
    for _, threshold in ipairs(grade_thresholds) do
        if score >= threshold.min then
            return threshold
        end
    end
    return grade_thresholds[#grade_thresholds]
end

-- Motion feedback with detailed coaching
local function motion_feedback(game, perfect, keys, par_keys, elapsed, par_time, blocked)
    if perfect then
        local perfect_messages = {
            kangaroo = "🦘 Perfect count jump! You nailed the vertical distance.",
            sniper = "🎯 Clean inline search! Target acquired with precision.",
            surgeon = "🔧 Clean text-object edit! Surgical precision achieved.",
            ghost = "👻 Clean structural jump! You moved like a ghost through brackets.",
            ninja = "🥷 Clean file navigation! You traversed with ninja speed.",
            ruler = "📏 Perfect yank & paste! You measured twice, cut once.",
        }
        return perfect_messages[game] or "💎 Perfect execution!"
    end

    local messages = {
        kangaroo = {
            keys = "Use one counted jump (e.g., 5j) instead of multiple small steps.",
            time = "Try to plan your jump count before moving.",
            blocked = "Avoid using bare j/k in Hard mode; always use a count prefix.",
        },
        sniper = {
            keys = "Use f/t to jump to the target, then ; to repeat to the last occurrence.",
            time = "Memorize the target character before you start moving.",
            blocked = "h/l are locked in Hard mode. Trust f/t and ; instead.",
        },
        surgeon = {
            keys = "Use ciw, ci\", ci(, etc. instead of manual character edits.",
            time = "Read the target text before entering insert mode.",
            blocked = "Destructive edits like x or d are not allowed. Use change-in text objects.",
        },
        ghost = {
            keys = "Use f/t to find the bracket, then % to jump across.",
            time = "Identify the bracket type before you start searching.",
            blocked = "Search motions are blocked in Hard mode. Use % for bracket matching.",
        },
        ninja = {
            keys = "Use gg, G, Ctrl-d/u, or :line_number for fast navigation.",
            time = "Read the target line number and plan your jump.",
            blocked = "h/l stepping is disabled. Use file navigation commands.",
        },
        ruler = {
            keys = "Use yy, yiw, yi\", etc. for yanking, then p/P for pasting.",
            time = "Plan your yank before executing the paste.",
            blocked = "Destructive operations are blocked. Use yank/paste only.",
        },
    }

    local game_msgs = messages[game] or {}
    local reasons = {}
    
    if keys > par_keys then
        reasons[#reasons + 1] = game_msgs.keys or "Use fewer keystrokes."
    end
    if elapsed > par_time then
        reasons[#reasons + 1] = game_msgs.time or "Move faster next time."
    end
    if blocked > 0 then
        reasons[#reasons + 1] = game_msgs.blocked or ("Avoid blocked attempts (" .. blocked .. " this round).")
    end
    
    if #reasons == 0 then
        return "Good execution. Tighten your timing for a perfect score."
    end
    
    return table.concat(reasons, " ")
end

-- Combo bonus calculation
local function calculate_combo_bonus(streak, perfect_chain)
    local bonus = 0
    
    -- Streak bonus
    if streak > 0 then
        bonus = bonus + math.floor(streak / 5) * 5
    end
    
    -- Perfect chain bonus
    if perfect_chain >= 3 then
        bonus = bonus + math.floor(perfect_chain / 3) * 3
    end
    
    return bonus
end

-- Speed bonus for completing under par time
local function calculate_speed_bonus(elapsed, par_time)
    if elapsed <= par_time * 0.5 then
        return 10  -- Lightning fast
    elseif elapsed <= par_time * 0.75 then
        return 5   -- Very fast
    elseif elapsed <= par_time then
        return 2   -- Under par
    end
    return 0
end

-- Efficiency bonus for using fewer keys than expected
local function calculate_efficiency_bonus(keys, par_keys)
    if keys <= par_keys * 0.5 then
        return 8   -- Extremely efficient
    elseif keys <= par_keys * 0.75 then
        return 4   -- Very efficient
    elseif keys <= par_keys then
        return 1   -- Efficient
    end
    return 0
end

function M.score_round(opts)
    local game = opts.game
    local difficulty = opts.difficulty or "Easy"
    local keys = opts.keys or 0
    local elapsed = opts.elapsed or 0
    local blocked = opts.blocked or 0
    local streak = opts.streak or 0
    local perfect_chain = opts.perfect_chain or 0
    
    local target = par[game] or { keys = 6, time = 6 }
    local multiplier = difficulty_multiplier[difficulty] or 1
    
    -- Calculate base scores
    local key_score = clamp(target.keys / math.max(keys, 1), 0, 1)
    local time_score = clamp(target.time / math.max(elapsed, 0.1), 0, 1)
    
    -- Penalties
    local blocked_penalty = blocked * 15
    
    -- Bonuses
    local speed_bonus = calculate_speed_bonus(elapsed, target.time)
    local efficiency_bonus = calculate_efficiency_bonus(keys, target.keys)
    local combo_bonus = calculate_combo_bonus(streak, perfect_chain)
    
    -- Calculate raw score (0-100)
    local raw = ((key_score * 50) + (time_score * 35) + 15) - blocked_penalty + speed_bonus + efficiency_bonus
    
    -- Apply difficulty multiplier
    local score = math.floor(clamp(raw, 5, 100) * multiplier)
    local base_score = math.floor(clamp(raw, 5, 100))
    
    -- Determine grade
    local grade_letter, grade_icon = grade(base_score)
    local grade_info = get_grade_info(base_score)
    
    -- Perfect round conditions
    local perfect = blocked == 0 and keys <= target.keys and elapsed <= target.time
    
    -- XP calculation
    local xp = math.max(1, math.floor((score / 15) + (perfect and 5 or 0) + combo_bonus))
    
    -- Streak milestone bonus XP
    if streak > 0 and streak % 5 == 0 then
        xp = xp + 15  -- Streak milestone
    end
    if streak > 0 and streak % 10 == 0 then
        xp = xp + 25  -- Major streak milestone
    end
    
    -- Feedback generation
    local feedback = motion_feedback(game, perfect, keys, target.keys, elapsed, target.time, blocked)
    
    -- Build detailed label
    local parts = {}
    parts[#parts + 1] = string.format("%s %s", grade_icon, grade_letter)
    parts[#parts + 1] = string.format("Score: %d", score)
    parts[#parts + 1] = string.format("Keys: %d", keys)
    parts[#parts + 1] = string.format("Time: %.1fs", elapsed)
    parts[#parts + 1] = string.format("+%d XP", xp)
    
    if perfect then
        parts[#parts + 1] = "PERFECT!"
    end
    if speed_bonus > 0 then
        parts[#parts + 1] = string.format("⚡+%d", speed_bonus)
    end
    if efficiency_bonus > 0 then
        parts[#parts + 1] = string.format("🎯+%d", efficiency_bonus)
    end
    if combo_bonus > 0 then
        parts[#parts + 1] = string.format("🔥+%d", combo_bonus)
    end
    if blocked > 0 then
        parts[#parts + 1] = string.format("🚫-%d", blocked)
    end
    
    local label = table.concat(parts, " | ")
    
    return {
        score = score,
        base_score = base_score,
        xp = xp,
        grade = grade_letter,
        grade_icon = grade_icon,
        grade_info = grade_info,
        perfect = perfect,
        keys = keys,
        elapsed = elapsed,
        blocked = blocked,
        feedback = feedback,
        label = label,
        bonuses = {
            speed = speed_bonus,
            efficiency = efficiency_bonus,
            combo = combo_bonus,
        },
        penalties = {
            blocked = blocked_penalty,
        },
        metrics = {
            key_efficiency = math.floor(key_score * 100),
            time_efficiency = math.floor(time_score * 100),
            par_keys = target.keys,
            par_time = target.time,
        },
    }
end

-- Adaptive difficulty system
function M.adaptive_level(perfect_chain, blocked_chain)
    if blocked_chain >= 3 then
        return -2  -- Significant recovery needed
    elseif blocked_chain >= 2 then
        return -1  -- Recovery round
    elseif perfect_chain >= 5 then
        return 2   -- Significant challenge increase
    elseif perfect_chain >= 3 then
        return 1   -- Challenge increase
    end
    return 0  -- Normal difficulty
end

-- Get difficulty-adjusted range for exercises
function M.get_difficulty_range(difficulty, base_min, base_max)
    local multiplier = difficulty_multiplier[difficulty] or 1
    return {
        min = math.max(1, math.floor(base_min * multiplier)),
        max = math.max(base_min + 1, math.floor(base_max * multiplier)),
    }
end

-- Generate star rating for display (1-5 stars)
function M.get_star_rating(score)
    if score >= 95 then
        return 5
    elseif score >= 80 then
        return 4
    elseif score >= 65 then
        return 3
    elseif score >= 50 then
        return 2
    elseif score >= 30 then
        return 1
    end
    return 0
end

-- Format score for display
function M.format_score(result)
    if not result then
        return "No score"
    end
    
    local stars = string.rep("★", M.get_star_rating(result.base_score or result.score))
    local empty_stars = string.rep("☆", 5 - #stars)
    
    return string.format(
        "%s%s %s | Score: %d | +%d XP | %s",
        stars,
        empty_stars,
        result.grade or "?",
        result.score or 0,
        result.xp or 0,
        result.feedback or ""
    )
end

-- Get performance summary for multiple rounds
function M.get_run_summary(results)
    if not results or #results == 0 then
        return "No rounds completed."
    end
    
    local total_score = 0
    local total_xp = 0
    local total_keys = 0
    local total_time = 0
    local perfect_count = 0
    local grades = {}
    
    for _, result in ipairs(results) do
        total_score = total_score + (result.score or 0)
        total_xp = total_xp + (result.xp or 0)
        total_keys = total_keys + (result.keys or 0)
        total_time = total_time + (result.elapsed or 0)
        if result.perfect then
            perfect_count = perfect_count + 1
        end
        local g = result.grade or "F"
        grades[g] = (grades[g] or 0) + 1
    end
    
    local avg_score = math.floor(total_score / #results)
    local avg_grade, _ = grade(avg_score)
    
    return {
        rounds = #results,
        total_score = total_score,
        total_xp = total_xp,
        total_keys = total_keys,
        total_time = total_time,
        perfect_count = perfect_count,
        perfect_rate = math.floor(perfect_count / #results * 100),
        avg_score = avg_score,
        avg_grade = avg_grade,
        grade_distribution = grades,
    }
end

-- Weekly challenge scoring
function M.calculate_weekly_score(daily_scores)
    if not daily_scores or #daily_scores == 0 then
        return 0
    end
    
    local total = 0
    for _, score in ipairs(daily_scores) do
        total = total + (score or 0)
    end
    
    -- Bonus for consistency (playing multiple days)
    local consistency_bonus = math.min(#daily_scores, 7) * 10
    
    return total + consistency_bonus
end

return M