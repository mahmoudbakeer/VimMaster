local M = {}

local HEADER_SIZE = 4

math.randomseed(os.time())

local function rand(min, max)
	if max < min then
		min, max = max, min
	end
	return math.random(min, max)
end

local function pick(items)
	return items[rand(1, #items)]
end

local function contains(items, value)
	for _, item in ipairs(items) do
		if item == value then
			return true
		end
	end
	return false
end

local recent_by_game = {}

local function pick_fresh(game, items, key_fn)
	key_fn = key_fn or function(item)
		return tostring(item)
	end

	local recent = recent_by_game[game] or {}
	local choices = {}
	for _, item in ipairs(items) do
		if not contains(recent, key_fn(item)) then
			choices[#choices + 1] = item
		end
	end

	local chosen = pick(#choices > 0 and choices or items)
	local key = key_fn(chosen)
	recent[#recent + 1] = key
	while #recent > math.min(15, math.max(5, math.floor(#items * 0.7))) do
		table.remove(recent, 1)
	end
	recent_by_game[game] = recent

	return chosen
end

local function trim(text)
	return (text or ""):gsub("^%s+", ""):gsub("%s+$", "")
end

local function chars(text)
	local out = {}
	for i = 1, #text do
		out[#out + 1] = text:sub(i, i)
	end
	return out
end

local function find_col(line, needle)
	local col = line:find(needle, 1, true)
	if not col then
		error("VimMaster template is missing target text: " .. tostring(needle))
	end
	return col - 1
end

local function make_header(name, state, context)
	local feedback = context and context.previous_feedback
	local adaptive = context and context.adaptive_level or 0
	local coaching = feedback or "Target is highlighted. Read the goal, then move with intent."
	if adaptive > 0 then
		coaching = coaching .. " Adaptive: sharper round."
	elseif adaptive < 0 then
		coaching = coaching .. " Adaptive: recovery round."
	end

	return {
		"🎯 VimMaster Mission: " .. name,
		state.objective or state.hint or "Reach the highlighted target.",
		state.objective and (state.hint or coaching) or coaching,
		"",
	}
end

local function with_header(name, state, context)
	local shifted = vim.tbl_deep_extend("force", {}, state)
	local lines = make_header(name, shifted, context)

	for _, line in ipairs(shifted.lines or {}) do
		lines[#lines + 1] = line
	end

	shifted.lines = lines
	shifted.cursor_row = (shifted.cursor_row or 0) + HEADER_SIZE
	shifted.target_row = (shifted.target_row or 0) + HEADER_SIZE
	if shifted.objective_line then
		shifted.objective_line = shifted.objective_line + HEADER_SIZE
	end

	return shifted
end

local function block_key(buf, lhs, message, flash)
	vim.keymap.set("n", lhs, function()
		flash(message)
		return "<Nop>"
	end, { buffer = buf, expr = true, silent = true, nowait = true })
end

local function adaptive_offset(context)
	return context and context.adaptive_level or 0
end

local registry = {}
local letters = chars("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ")

-- ============================================================
-- KANGAROO: Relative Jump Training (30+ exercises)
-- ============================================================
registry.kangaroo = {
	name = "Kangaroo",
	event = "CursorMoved",
	spawn = function(difficulty, context)
		local adaptive = adaptive_offset(context)
		local ranges = {
			Easy = { 2, 6 },
			Medium = { 2, 9 },
			Hard = { 2, 16 },
		}
		local range = ranges[difficulty] or ranges.Easy
		local distance = rand(math.max(2, range[1] + adaptive), math.min(range[2], range[2] + adaptive))
		local go_down = rand(0, 1) == 1

		local cursor_row, target_row
		if go_down then
			cursor_row = 4
			target_row = cursor_row + distance + 1
		else
			target_row = 4
			cursor_row = target_row + distance + 1
		end

		local scenarios = {
			-- Code tokens (30+ unique scenarios)
			{ token = "title", line = '  "title": "VimMaster Plugin",' },
			{ token = "version", line = '  "version": "2.1.4",' },
			{ token = "author", line = '  "author": "Open Source Community",' },
			{ token = "dependencies", line = '  "dependencies": {' },
			{ token = "description", line = '  "description": "A gamified training tool",' },
			{ token = "class", line = '<div class="container main-layout">', target = "class" },
			{ token = "href", line = '  <a href="https://github.com">', target = "href" },
			{ token = "src", line = '  <img src="/assets/logo.png" alt="Logo">', target = "src" },
			{ token = "button", line = '<button type="submit">Save</button>', target = "button" },
			{ token = "header", line = "## Header Level 2: Project Setup", target = "Header Level 2" },
			{ token = "list", line = "* Item 1: Initialize repository", target = "Item 1" },
			{ token = "documentation", line = "Please read the **documentation** first.", target = "documentation" },
			{ token = "quote", line = '> "Code is read much more often than it is written."', target = "quote" },
			{ token = "link", line = "[Click here to view the guide](./docs/guide.md)", target = "Click here to view the guide" },
			{ token = "image", line = "![Architecture Diagram](./assets/arch.png)", target = "image" },
			{ token = "port", line = "port: 8080", target = "port" },
			{ token = "host", line = 'host: "localhost"', target = "host" },
			{ token = "environment", line = 'environment: "production"', target = "environment" },
			{ token = "timeout", line = "timeout_seconds: 30", target = "timeout" },
			{ token = "enabled", line = "feature_flag_enabled: true", target = "enabled" },
			{ token = "return", line = "  return result;", target = "return" },
			{ token = "function", line = "function calculateTotal(items) {", target = "function" },
			{ token = "while", line = "while (index < limit) {", target = "while" },
			{ token = "catch", line = "} catch (error) {", target = "catch" },
			{ token = "import", line = "import { utils } from './utils';", target = "import" },
			{ token = "export", line = "export default App;", target = "export" },
			{ token = "const", line = "const DEFAULT_PORT = 3000;", target = "const" },
			{ token = "require", line = "require('express')", target = "require" },
			{ token = "module", line = "module.exports = config;", target = "module" },
			{ token = "constructor", line = "  constructor(name) { this.name = name; }", target = "constructor" },
			{ token = "extends", line = "class User extends BaseModel {", target = "extends" },
			{ token = "interface", line = "interface User {", target = "interface" },
			{ token = "async", line = "async function fetchData() {", target = "async" },
			{ token = "await", line = "  const data = await fetch(url);", target = "await" },
			{ token = "try", line = "try {", target = "try" },
			{ token = "finally", line = "} finally {", target = "finally" },
			{ token = "switch", line = "switch (state) {", target = "switch" },
			{ token = "case", line = "  case 'ON': break;", target = "case" },
			{ token = "default", line = "  default: return null;", target = "default" },
			{ token = "enabled", line = "feature_flag_enabled: true" },
			{ token = "return", line = "  return result;" },
			{ token = "function", line = "function calculateTotal(items) {" },
			{ token = "while", line = "while (index < limit) {" },
			{ token = "catch", line = "} catch (error) {" },
			{ token = "import", line = "import { utils } from './utils';" },
			{ token = "export", line = "export default App;" },
			{ token = "const", line = "const DEFAULT_PORT = 3000;" },
			{ token = "require", line = "require('express')" },
			{ token = "module", line = "module.exports = config;" },
			{ token = "constructor", line = "  constructor(name) { this.name = name; }" },
			{ token = "extends", line = "class User extends BaseModel {" },
			{ token = "interface", line = "interface User {" },
			{ token = "async", line = "async function fetchData() {" },
			{ token = "await", line = "  const data = await fetch(url);" },
			{ token = "try", line = "try {" },
			{ token = "finally", line = "} finally {" },
			{ token = "switch", line = "switch (state) {" },
			{ token = "case", line = "  case 'ON': break;" },
			{ token = "default", line = "  default: return null;" },
		}

		local filler = {
			'  "scripts": { "test": "jest" },',
			'<span class="badge">New</span>',
			"The quick brown fox jumps over the lazy dog.",
			"1. First step in the process",
			"DEBUG: Connection established successfully.",
			"max_connections: 100",
			"let counter = 0;",
			"if (isValid) { process(); }",
			"## Notes and References",
			"  margin-bottom: 16px;",
			"TODO: Implement error handling",
			"// Generated code - do not edit",
			"  <!-- comment placeholder -->",
			"  console.log('Status: OK');",
			"  padding: 1rem 2rem;",
		}

		local scenario = pick_fresh("kangaroo", scenarios, function(item)
			return item.line
		end)

		local total = math.max(cursor_row, target_row) + 6
		local lines = {}

		for row = 0, total - 1 do
			if row == target_row then
				lines[#lines + 1] = scenario.line
			elseif row == cursor_row then
				lines[#lines + 1] = "START: count the visible distance from here"
			else
				lines[#lines + 1] = filler[((row + rand(0, #filler - 1)) % #filler) + 1]
			end
		end

		return {
			lines = lines,
			target_row = target_row,
			target_col = find_col(scenario.line, scenario.token),
			target_len = #scenario.token,
			cursor_row = cursor_row,
			cursor_col = 0,
			objective = string.format(
				"Goal: jump %s %d visible lines to %q.",
				go_down and "down" or "up",
				distance,
				scenario.token
			),
			hint = difficulty == "Hard" and "Hard: bare j/k are blocked; use a count prefix like 5j or 5k."
				or "Use a counted vertical jump (like 5j or 5k), then move to the highlighted word.",
			expected_keys = distance <= 5 and 3 or 4,
		}
	end,
	check_victory = function(buf, state)
		local win = vim.fn.bufwinid(buf)
		if win == -1 then
			return false
		end
		local pos = vim.api.nvim_win_get_cursor(win)
		return (pos[1] - 1) == state.target_row and pos[2] == state.target_col
	end,
	setup_blockers = function(buf, state, flash)
		if state.difficulty ~= "Hard" then
			return
		end
		for _, key in ipairs({ "j", "k" }) do
			vim.keymap.set("n", key, function()
				if vim.v.count == 0 then
					flash("Use a count prefix in Hard mode (e.g., 5j).")
					return "<Nop>"
				end
				return key
			end, { buffer = buf, expr = true, silent = true, nowait = true })
		end
	end,
}

-- ============================================================
-- SNIPER: Inline Search Training (30+ exercises)
-- ============================================================
registry.sniper = {
	name = "Sniper",
	event = "CursorMoved",
	spawn = function(difficulty, context)
		local adaptive = adaptive_offset(context)
		local count = difficulty == "Easy" and rand(1, 3) or difficulty == "Medium" and rand(3, 5) or rand(4, 7)
		count = math.max(1, math.min(7, count + adaptive))

		local target_chars =
			{ "=", '"', "'", "-", "_", "*", ".", "<", ">", ":", ";", ",", "|", "/", "@", "#", "$", "%", "&", "+" }
		local target = pick_fresh("sniper_target", target_chars)
		local len = difficulty == "Easy" and rand(50, 65) or difficulty == "Medium" and rand(65, 80) or rand(78, 95)
		local line_chars = {}
		local positions = {}

		for i = 1, len do
			line_chars[i] = pick(letters)
		end

		while #positions < count do
			local pos = rand(8, len - 4)
			if not contains(positions, pos) then
				positions[#positions + 1] = pos
			end
		end

		table.sort(positions)
		for _, pos in ipairs(positions) do
			line_chars[pos] = target
		end

		local prefixes = {
			"background-color: ",
			"margin-right: ",
			"font-family: ",
			"border-radius: ",
			"box-shadow: ",
			'"timestamp": ',
			'"status_code": ',
			'"user_id": ',
			'"session_token": ',
			'"latency_ms": ',
			"INFO [main] - ",
			"ERROR [auth] - ",
			"WARN [cache] - ",
			"DEBUG [http] - ",
			"TRACE [db] - ",
			"user.email = ",
			"config.timeout = ",
			"app.version = ",
			"server.port = ",
			"db.host = ",
			"export const ",
			"default_value: ",
			"max_retries: ",
			"API_ENDPOINT = ",
			"CACHE_TTL = ",
			"SECRET_KEY = ",
			"LOG_LEVEL = ",
			"var result = ",
			"let output = ",
			"return data.",
		}
		local suffixes = {
			";",
			",",
			" // adjust this",
			" ",
			" /* overrides global */",
			" # end",
			" | pipe",
			" --flag",
			" (default)",
			" [index]",
		}
		local line = pick_fresh("sniper_prefix", prefixes)
			.. table.concat(line_chars)
			.. pick_fresh("sniper_suffix", suffixes)
		local target_col = 0
		local search_from = 1
		while true do
			local found = line:find(target, search_from, true)
			if not found then
				break
			end
			target_col = found - 1
			search_from = found + 1
		end

		local row = 5
		local lines = {}
		for i = 0, 12 do
			if i == row then
				lines[#lines + 1] = line
			else
				lines[#lines + 1] = "  plain text scan lane " .. i
			end
		end

		return {
			lines = lines,
			target_row = row,
			target_col = target_col,
			target_len = 1,
			cursor_row = row,
			cursor_col = 0,
			objective = string.format("Goal: land on the rightmost %q.", target),
			hint = count == 1 and "Use f or t from the start of the line."
				or string.format("Use f/t, then repeat with ; until the final occurrence (%d targets).", count),
			expected_keys = count == 1 and 2 or count + 1,
		}
	end,
	check_victory = function(buf, state)
		local win = vim.fn.bufwinid(buf)
		if win == -1 then
			return false
		end
		local pos = vim.api.nvim_win_get_cursor(win)
		return (pos[1] - 1) == state.target_row and pos[2] == state.target_col
	end,
	setup_blockers = function(buf, state, flash)
		if state.difficulty ~= "Hard" then
			return
		end
		for _, key in ipairs({ "h", "l", "<Left>", "<Right>" }) do
			block_key(buf, key, "h/l are disabled. Use f, t, ;, and ,.", flash)
		end
	end,
}

-- ============================================================
-- SURGEON: Text Object Training (30+ exercises)
-- ============================================================
registry.surgeon = {
	name = "Surgeon",
	event = "InsertLeave",
	spawn = function(difficulty, context)
		local adaptive = adaptive_offset(context)
		local templates = {
			-- ciw group
			{
				line = "feature_enabled = true",
				target = "feature_enabled = false",
				from = "true",
				to = "false",
				tool = "ciw",
			},
			{
				line = "const MAX_LIMIT = 50;",
				target = "const MAX_LIMIT = 100;",
				from = "50",
				to = "100",
				tool = "ciw",
			},
			{ line = "padding: 10px;", target = "padding: 20px;", from = "10px", to = "20px", tool = "ciw" },
			{ line = "display: block;", target = "display: flex;", from = "block", to = "flex", tool = "ciw" },
			{
				line = "font-weight: bold;",
				target = "font-weight: normal;",
				from = "bold",
				to = "normal",
				tool = "ciw",
			},
			{ line = "color: #FFFFFF;", target = "color: #000000;", from = "#FFFFFF", to = "#000000", tool = "ciw" },
			{
				line = "align-items: center;",
				target = "align-items: flex-start;",
				from = "center",
				to = "flex-start",
				tool = "ciw",
			},
			{ line = "border-color: red;", target = "border-color: blue;", from = "red", to = "blue", tool = "ciw" },
			{ line = "width: 100%;", target = "width: 50%;", from = "100%", to = "50%", tool = "ciw" },
			{ line = "opacity: 0.5;", target = "opacity: 1.0;", from = "0.5", to = "1.0", tool = "ciw" },

			-- ci" group
			{
				line = 'let status = "pending";',
				target = 'let status = "resolved";',
				from = "pending",
				to = "resolved",
				tool = 'ci"',
			},
			{ line = '"theme": "light",', target = '"theme": "dark",', from = "light", to = "dark", tool = 'ci"' },
			{
				line = '<button class="primary">',
				target = '<button class="secondary">',
				from = "primary",
				to = "secondary",
				tool = 'ci"',
			},
			{ line = '<div id="header">', target = '<div id="footer">', from = "header", to = "footer", tool = 'ci"' },
			{ line = '"role": "admin"', target = '"role": "guest"', from = "admin", to = "guest", tool = 'ci"' },
			{
				line = '"environment": "dev"',
				target = '"environment": "prod"',
				from = "dev",
				to = "prod",
				tool = 'ci"',
			},
			{
				line = '"log_level": "info"',
				target = '"log_level": "debug"',
				from = "info",
				to = "debug",
				tool = 'ci"',
			},

			-- ci' group
			{
				line = "print('hello world')",
				target = "print('goodbye world')",
				from = "hello world",
				to = "goodbye world",
				tool = "ci'",
			},
			{
				line = "log.error('Connection failed')",
				target = "log.error('Timeout')",
				from = "Connection failed",
				to = "Timeout",
				tool = "ci'",
			},
			{
				line = "require('old-module')",
				target = "require('new-module')",
				from = "old-module",
				to = "new-module",
				tool = "ci'",
			},
			{
				line = "assert(x > 0, 'invalid')",
				target = "assert(x > 0, 'valid')",
				from = "invalid",
				to = "valid",
				tool = "ci'",
			},

			-- ci( group
			{
				line = "[Read More](http://old-link.com)",
				target = "[Read More](http://new-link.com)",
				from = "http://old-link.com",
				to = "http://new-link.com",
				tool = "ci(",
			},
			{
				line = "![Alt Text](image1.png)",
				target = "![Alt Text](image2.png)",
				from = "image1.png",
				to = "image2.png",
				tool = "ci(",
			},
			{
				line = "if (count > 0)",
				target = "if (count == 0)",
				from = "count > 0",
				to = "count == 0",
				tool = "ci(",
			},
			{ line = "while (isValid)", target = "while (!isValid)", from = "isValid", to = "!isValid", tool = "ci(" },
			{
				line = "console.log(variable)",
				target = "console.log(value)",
				from = "variable",
				to = "value",
				tool = "ci(",
			},
			{ line = "return (a + b)", target = "return (a * b)", from = "a + b", to = "a * b", tool = "ci(" },

			-- ci[ group
			{
				line = 'tags: ["bug", "ui"]',
				target = 'tags: ["feature", "ui"]',
				from = '"bug", "ui"',
				to = '"feature", "ui"',
				tool = "ci[",
			},
			{ line = "items[0] = 'first'", target = "items[0] = 'last'", from = "first", to = "last", tool = "ci]" },
			{ line = "arr[1] = 'old'", target = "arr[1] = 'new'", from = "old", to = "new", tool = "ci]" },

			-- ci{ group
			{
				line = "return { success: false }",
				target = "return { success: true }",
				from = "success: false",
				to = "success: true",
				tool = "ci{",
			},
			{
				line = "import { Header } from './components'",
				target = "import { Footer } from './components'",
				from = "Header",
				to = "Footer",
				tool = "ci{",
			},
			{
				line = "export { oldFunc }",
				target = "export { newFunc }",
				from = "oldFunc",
				to = "newFunc",
				tool = "ci{",
			},
		}

		local max_index = difficulty == "Easy" and 8 or difficulty == "Medium" and 20 or #templates
		local min_index = difficulty == "Hard" and 6 or 1
		local pool = {}
		for i = min_index, math.min(max_index, math.max(min_index, max_index + adaptive)) do
			pool[#pool + 1] = templates[math.max(1, math.min(#templates, i))]
		end
		local template = pick_fresh("surgeon", pool, function(item)
			return item.line
		end)

		local context_lines = {
			"Daily note",
			"Travel form",
			"House checklist",
			"Personal reminder",
			"Shared calendar",
			"Recipe draft",
			"Meeting notes",
			"Shopping list",
			"Workout plan",
			"Code snippet",
		}

		local lines = {
			pick_fresh("surgeon_context", context_lines),
			"",
			"Edit exactly one text object below.",
			"",
			template.line,
			"",
			"Leave the rest unchanged.",
		}

		return {
			lines = lines,
			target_row = 4,
			target_col = find_col(template.line, template.from),
			target_len = #template.from,
			cursor_row = 4,
			cursor_col = 0,
			objective = string.format("Goal: change %q into %q.", template.from, template.to),
			hint = string.format("Suggested motion: %s. Final line: %s", template.tool, template.target),
			expected = template.target,
			expected_keys = #template.tool + #template.to + 2,
			editable = true,
		}
	end,
	check_victory = function(buf, state)
		if not vim.api.nvim_buf_is_valid(buf) then
			return false
		end
		local lines = vim.api.nvim_buf_get_lines(buf, state.target_row, state.target_row + 1, false)
		if not lines or #lines == 0 then
			return false
		end
		return trim(lines[1]) == trim(state.expected)
	end,
	setup_blockers = function(buf, state, flash)
		if state.difficulty ~= "Hard" then
			return
		end
		for _, key in ipairs({ "x", "X", "d", "D", "r", "s" }) do
			block_key(buf, key, 'Use text objects such as ciw, ci", ci), or ci}.', flash)
		end
	end,
}

-- ============================================================
-- GHOST: Bracket Jump Training (30+ exercises)
-- ============================================================
registry.ghost = {
	name = "Ghost",
	event = "CursorMoved",
	spawn = function(difficulty, context)
		local adaptive = adaptive_offset(context)
		local templates = {
			-- Function blocks
			{
				lines = { "function process() {", "  setup();", "  execute();", "}" },
				cursor = { 0, 0 },
				target = { 3, "}" },
				objective = "Goal: cross the function braces.",
			},
			{
				lines = { "function init() {", "  configure();", "  start();", "}" },
				cursor = { 0, 0 },
				target = { 3, "}" },
				objective = "Goal: cross the init function.",
			},
			{
				lines = { "function cleanup() {", "  disconnect();", "  reset();", "}" },
				cursor = { 0, 0 },
				target = { 3, "}" },
				objective = "Goal: cross the cleanup function.",
			},
			{
				lines = { "const handler = () => {", "  process();", "};" },
				cursor = { 0, 0 },
				target = { 2, "}" },
				objective = "Goal: cross the arrow function.",
			},

			-- Conditionals
			{
				lines = { "if (condition) {", "  return true;", "}" },
				cursor = { 0, 0 },
				target = { 2, "}" },
				objective = "Goal: cross the if-statement.",
			},
			{
				lines = { "if (x > 0) {", "  doA();", "} else {", "  doB();", "}" },
				cursor = { 0, 0 },
				target = { 4, "}" },
				objective = "Goal: cross the else block.",
			},
			{
				lines = { "switch (state) {", "  case 1: break;", "  default: break;", "}" },
				cursor = { 0, 0 },
				target = { 3, "}" },
				objective = "Goal: cross the switch.",
			},

			-- Loops
			{
				lines = { "while (true) {", "  listen();", "  respond();", "}" },
				cursor = { 0, 0 },
				target = { 3, "}" },
				objective = "Goal: cross the while loop.",
			},
			{
				lines = { "for (let i=0; i<10; i++) {", "  sum += i;", "}" },
				cursor = { 0, 0 },
				target = { 2, "}" },
				objective = "Goal: cross the for loop.",
			},
			{
				lines = { "do {", "  process();", "} while (cond);" },
				cursor = { 0, 0 },
				target = { 2, "}" },
				objective = "Goal: cross the do-while.",
			},

			-- Try-catch
			{
				lines = { "try {", "  riskyOp();", "} catch (e) {", "  recover();", "}" },
				cursor = { 0, 0 },
				target = { 4, "}" },
				objective = "Goal: cross the catch block.",
			},
			{
				lines = { "try {", "  connect();", "} finally {", "  cleanup();", "}" },
				cursor = { 0, 0 },
				target = { 4, "}" },
				objective = "Goal: cross the finally block.",
			},

			-- Objects/JSON
			{
				lines = { '"user": {', '  "name": "Alice",', '  "age": 30', "}" },
				cursor = { 0, 0 },
				target = { 3, "}" },
				objective = "Goal: cross the JSON object.",
			},
			{
				lines = { "const config = {", "  host: 'localhost',", "  port: 8080", "};" },
				cursor = { 0, 0 },
				target = { 3, "}" },
				objective = "Goal: cross the config object.",
			},
			{
				lines = { "class App {", "  constructor() {}", "  mount() {}", "}" },
				cursor = { 0, 0 },
				target = { 3, "}" },
				objective = "Goal: cross the class body.",
			},
			{
				lines = { "export default {", "  name: 'App',", "  version: '1.0'", "}" },
				cursor = { 0, 0 },
				target = { 3, "}" },
				objective = "Goal: cross the export object.",
			},

			-- Arrays
			{
				lines = { '"items": [', '  "apple",', '  "banana"', "]" },
				cursor = { 0, 0 },
				target = { 3, "]" },
				objective = "Goal: cross the JSON array.",
			},
			{
				lines = { "matrix = [", "  [1, 2],", "  [3, 4]", "]" },
				cursor = { 0, 0 },
				target = { 3, "]" },
				objective = "Goal: cross the 2D array.",
			},
			{
				lines = { "dependencies: [", "  'core',", "  'ui-components',", "]" },
				cursor = { 0, 0 },
				target = { 3, "]" },
				objective = "Goal: cross the YAML list.",
			},

			-- Functions/Args
			{
				lines = { "math.max(", "  calculate(a),", "  calculate(b)", ")" },
				cursor = { 0, 0 },
				target = { 3, ")" },
				objective = "Goal: cross the function args.",
			},
			{
				lines = { "return (", "  a + b *", "  (c - d)", ");" },
				cursor = { 0, 0 },
				target = { 3, ")" },
				objective = "Goal: cross the math expression.",
			},
			{
				lines = { "if (", "  x > 0 &&", "  y > 0", ") {" },
				cursor = { 0, 0 },
				target = { 3, ")" },
				objective = "Goal: cross the multi-line condition.",
			},

			-- CSS
			{
				lines = { "@media (max-width: 600px) {", "  .container {", "    width: 100%;", "  }", "}" },
				cursor = { 0, 0 },
				target = { 4, "}" },
				objective = "Goal: cross the CSS media query.",
			},
			{
				lines = { ".header {", "  display: flex;", "  margin: 0 auto;", "}" },
				cursor = { 0, 0 },
				target = { 3, "}" },
				objective = "Goal: cross the CSS class.",
			},

			-- Test blocks
			{
				lines = { "describe('suite', () => {", "  it('test', () => {});", "});" },
				cursor = { 0, 0 },
				target = { 2, "}" },
				objective = "Goal: cross the test block.",
			},
			{
				lines = { "test('feature', () => {", "  expect(x).toBe(y);", "});" },
				cursor = { 0, 0 },
				target = { 2, "}" },
				objective = "Goal: cross the test case.",
			},

			-- Type definitions
			{
				lines = { "interface User {", "  id: string;", "  email: string;", "}" },
				cursor = { 0, 0 },
				target = { 3, "}" },
				objective = "Goal: cross the interface.",
			},
			{
				lines = { "type Payload = {", "  data: any;", "  meta: any;", "};" },
				cursor = { 0, 0 },
				target = { 3, "}" },
				objective = "Goal: cross the type definition.",
			},
			{
				lines = { "enum Status {", "  PENDING,", "  ACTIVE,", "  DONE,", "}" },
				cursor = { 0, 0 },
				target = { 4, "}" },
				objective = "Goal: cross the enum.",
			},

			-- Callbacks
			{
				lines = { "setTimeout(() => {", "  console.log('done');", "}, 1000);" },
				cursor = { 0, 0 },
				target = { 2, "}" },
				objective = "Goal: cross the callback.",
			},
			{
				lines = { "promise.then(data => {", "  process(data);", "}).catch(err => {", "  handle(err);", "});" },
				cursor = { 0, 0 },
				target = { 4, "}" },
				objective = "Goal: cross the catch handler.",
			},

			-- Generators
			{
				lines = { "function* gen() {", "  yield 1;", "  yield 2;", "}" },
				cursor = { 0, 0 },
				target = { 3, "}" },
				objective = "Goal: cross the generator.",
			},
		}

		local max_index = difficulty == "Easy" and 6 or difficulty == "Medium" and 18 or #templates
		local min_index = difficulty == "Hard" and 5 or 1
		local pool = {}
		for i = min_index, math.min(max_index, math.max(min_index, max_index + adaptive)) do
			pool[#pool + 1] = templates[math.max(1, math.min(#templates, i))]
		end
		local template = pick_fresh("ghost", pool, function(item)
			return table.concat(item.lines, "\n")
		end)

		local cursor_row, cursor_col = template.cursor[1], template.cursor[2]
		local target_row = template.target[1]
		local target_char = template.target[2]
		local target_col = find_col(template.lines[target_row + 1], target_char)

		return {
			lines = template.lines,
			target_row = target_row,
			target_col = target_col,
			target_len = 1,
			cursor_row = cursor_row,
			cursor_col = cursor_col,
			objective = template.objective,
			hint = "Find the bracket with f/t, then jump across with %.",
			expected_keys = 3,
		}
	end,
	check_victory = function(buf, state)
		local win = vim.fn.bufwinid(buf)
		if win == -1 then
			return false
		end
		local pos = vim.api.nvim_win_get_cursor(win)
		return (pos[1] - 1) == state.target_row and pos[2] == state.target_col
	end,
	setup_blockers = function(buf, state, flash)
		if state.difficulty ~= "Hard" then
			return
		end
		for _, key in ipairs({ "f", "F", "t", "T", "/", "?" }) do
			block_key(buf, key, "Search motions are disabled. Use %.", flash)
		end
	end,
}

-- ============================================================
-- NINJA: File Navigation Training (30+ exercises)
-- ============================================================
registry.ninja = {
	name = "Ninja",
	event = "CursorMoved",
	spawn = function(difficulty, context)
		local adaptive = adaptive_offset(context)
		local total = difficulty == "Easy" and rand(40, 55) or difficulty == "Medium" and rand(55, 75) or rand(70, 100)
		local cursor_row = rand(1, 8)
		local min_target = math.floor(total * (0.42 + adaptive * 0.05))
		local target_row = rand(math.max(10, min_target), total - 4)

		if difficulty == "Hard" and math.abs(target_row - cursor_row) < 30 then
			target_row = total - 3
		end

		local sections = {
			"## Section 01: Project Setup",
			"## Section 02: Configuration",
			"## Section 03: Authentication",
			"## Section 04: Routing",
			"## Section 05: Database Schema",
			"## Section 06: Models",
			"## Section 07: Views",
			"## Section 08: Controllers",
			"## Section 09: Middleware",
			"## Section 10: Utilities",
			"## Section 11: Constants",
			"## Section 12: Error Handling",
			"## Section 13: Logging",
			"## Section 14: Testing",
			"## Section 15: Deployment",
			"## Section 16: API Reference",
			"## Section 17: CLI Commands",
			"## Section 18: Troubleshooting",
			"## Section 19: Performance",
			"## Section 20: Security",
			"## Section 21: Accessibility",
			"## Section 22: Internationalization",
			"## Section 23: Migration Guide",
			"## Section 24: Changelog",
			"## Section 25: FAQ",
		}
		local fillers = {
			"// Initialize the main application module",
			'"version": "2.1.4",',
			"function validateInput(data) {",
			"  return true;",
			"}",
			"const DEFAULT_PORT = 3000;",
			"export default App;",
			"",
			"padding: 1rem;",
			"import { router } from './router';",
			"console.log('Server started...');",
			"if (error) throw error;",
			"module.exports = config;",
			"class User {",
			"  constructor(name) { this.name = name; }",
			"  <!-- Template section -->",
			'  <div class="wrapper">',
			"  <!-- End template -->",
			"  $ npm install",
			'  $ git commit -m "update"',
			"  TODO: Refactor this section",
			"  NOTE: Performance critical path",
			"  FIXME: Handle edge case",
			"  OPTIMIZE: Reduce complexity",
			"  REVIEW: Security implications",
		}

		local lines = {}
		for i = 0, total - 1 do
			if i % 12 == 1 then
				local section_index = (math.floor(i / 12) % #sections) + 1
				lines[#lines + 1] = sections[section_index]
			else
				lines[#lines + 1] = fillers[((i + rand(0, #fillers - 1)) % #fillers) + 1]
			end
		end

		local display_target_line = target_row + HEADER_SIZE + 1
		local target_reasons = {
			"land on the boarding reminder",
			"reach the receipt checkpoint",
			"stop on the family call note",
			"jump to the grocery total",
			"arrive at the workshop address",
			"find the packing deadline",
			"visit the quiet reading note",
			"reach the balcony plant reminder",
			"stop at the dinner reservation",
			"jump to the weekly review line",
			"locate the meeting agenda",
			"find the budget summary",
			"reach the flight confirmation",
			"stop at the hotel booking",
			"jump to the delivery tracking",
			"find the prescription refill",
			"reach the maintenance schedule",
			"stop at the subscription renewal",
			"jump to the event reminder",
			"locate the backup verification",
			"find the license key",
			"reach the payment confirmation",
			"stop at the shipping notification",
			"jump to the appointment confirmation",
			"locate the warranty registration",
			"find the return authorization",
			"reach the invoice summary",
			"stop at the policy update",
			"jump to the security alert",
			"locate the update notification",
		}
		local target_text = string.format(
			"-- TARGET LINE %d: %s",
			target_row + HEADER_SIZE + 1,
			pick_fresh("ninja_reason", target_reasons)
		)
		lines[target_row + 1] = target_text

		return {
			lines = lines,
			target_row = target_row,
			target_col = 0,
			target_len = #target_text,
			cursor_row = cursor_row,
			cursor_col = 0,
			objective = string.format("Goal: jump to displayed line %d.", target_row + HEADER_SIZE + 1),
			hint = string.format("Target preview: %s", target_text),
			persistent_goal = string.format("Ninja target: line %d", target_row + HEADER_SIZE + 1),
			objective_line = target_row,
			expected_keys = difficulty == "Hard" and 4 or 6,
		}
	end,
	check_victory = function(buf, state)
		local win = vim.fn.bufwinid(buf)
		if win == -1 then
			return false
		end
		local pos = vim.api.nvim_win_get_cursor(win)
		return (pos[1] - 1) == state.target_row
	end,
	setup_blockers = function(buf, state, flash)
		if state.difficulty ~= "Hard" then
			return
		end
		for _, key in ipairs({ "h", "l", "<Left>", "<Right>" }) do
			block_key(buf, key, "Stepping is disabled. Use line navigation commands.", flash)
		end
	end,
}

-- ============================================================
-- RULER: Yank/Paste Mastery Training (30+ exercises)
-- ============================================================
registry.ruler = {
	name = "Ruler",
	event = "TextChanged",
	spawn = function(difficulty, context)
		local adaptive = adaptive_offset(context)

		local templates = {
			-- Single line yank & paste
			{
				lines = { "The quick brown fox", "jumps over the lazy dog", "near the river bank." },
				source = { row = 0, text = "The quick brown fox" },
				target = { row = 2, col = 0, after = "near" },
				instruction = "Copy line 1 and paste it after 'near' on line 3.",
				expected = "near The quick brown fox the river bank.",
				tool = "yy",
				objective = "Yank line 1 (yy) → go to line 3 → paste after 'near' (p)",
			},
			{
				lines = { "Hello World", "This is a test", "End of file" },
				source = { row = 0, text = "Hello World" },
				target = { row = 2, col = 0, after = "End" },
				instruction = "Copy line 1 and paste it after 'End' on line 3.",
				expected = "End Hello World of file",
				tool = "yy",
				objective = "Yank line 1 (yy) → go to line 3 → paste after 'End' (p)",
			},
			{
				lines = { "const x = 1;", "let y = 2;", "var z = 3;" },
				source = { row = 0, text = "const x = 1;" },
				target = { row = 2, col = 0, before = "var" },
				instruction = "Copy line 1 and paste it before line 3.",
				expected = "const x = 1;\nvar z = 3;",
				tool = "yy",
				objective = "Copy line 1 (yy) → go to line 3 → paste above (P)",
			},
			{
				lines = { "import React", "import Vue", "import Angular" },
				source = { row = 1, text = "import Vue" },
				target = { row = 2, col = 0, before = "import Angular" },
				instruction = "Copy line 2 and paste it above line 3.",
				expected = "import Vue\nimport Angular",
				tool = "yy",
				objective = "Copy line 2 (yy) → go to line 3 → paste above (P)",
			},
			{
				lines = { "<title>Old</title>", "<body>Content</body>", "</html>" },
				source = { row = 0, text = "<title>Old</title>" },
				target = { row = 2, col = 0, after = "</html>" },
				instruction = "Copy line 1 and paste it after '</html>' on line 3.",
				expected = "</html>\n<title>Old</title>",
				tool = "yy",
				objective = "Copy line 1 (yy) → go below line 3 → paste (p)",
			},

			-- Word yank & paste
			{
				lines = { "function calculateTotal", "  return sum" },
				source = { row = 0, text = "calculateTotal" },
				target = { row = 1, col = 0, after = "sum" },
				instruction = "Copy word 'calculateTotal' and paste it after 'sum' on line 2.",
				expected = "  return sum calculateTotal",
				tool = "yiw",
				objective = "Copy word with yiw → go to line 2 → paste after 'sum' (p)",
				{
					lines = { "const userName = 'admin'", "console.log(user)", "// end" },
					source = { row = 0, text = "userName" },
					target = { row = 1, col = 0, after = "log" },
					instruction = "Copy word 'userName' and paste it after 'log' on line 2.",
					expected = "console.log userName(user)",
					tool = "yiw",
					objective = "Copy word with yiw → go to line 2 → paste after 'log' (p)",
				},
				lines = { "let firstName = 'John'", "let lastName = 'Doe'", "let fullName = ''" },
				source = { row = 0, text = "firstName" },
				target = { row = 2, col = 0, after = "fullName" },
				instruction = "Copy word 'firstName' and paste after 'fullName' on line 3.",
				expected = "let fullName = firstName''",
				tool = "yiw",
				objective = "Yank word with yiw → go to line 3 → paste after 'fullName' (p)",
			},
			{
				lines = { "margin-top: 10px", "margin-bottom: 20px", "padding: same;" },
				source = { row = 0, text = "10px" },
				target = { row = 2, col = 0, after = "same" },
				instruction = "Copy '10px' and paste after 'same' on line 3.",
				expected = "padding: same 10px;",
				tool = "yiw",
				objective = "Yank word with yiw → go to line 3 → paste after 'same' (p)",
			},
			{
				lines = { "export { Header }", "export { Footer }", "export { Sidebar }" },
				source = { row = 1, text = "Footer" },
				target = { row = 0, col = 0, after = "Header" },
				instruction = "Copy 'Footer' and paste after 'Header' on line 1.",
				expected = "export { Header Footer }",
				tool = "yiw",
				objective = "Yank word with yiw → stay on line 1 → paste after 'Header' (p)",
			},

			-- In-word yank & paste (yi")
			{
				lines = { 'let name = "Alice"', 'let greeting = "Hello"' },
				source = { row = 0, text = "Alice" },
				target = { row = 1, col = 0, after = "Hello" },
				instruction = 'Copy "Alice" (including quotes) and paste after "Hello".',
				expected = 'let greeting = "Hello" "Alice"',
				tool = 'yi"',
				objective = 'Yank inside quotes with yi" → paste after "Hello"',
			},
			{
				lines = { '<div class="container">', '<span class="badge">' },
				source = { row = 0, text = "container" },
				target = { row = 1, col = 0, after = "badge" },
				instruction = 'Copy inside quotes "container" and paste inside "badge" quotes.',
				expected = '<span class="badge container">',
				tool = 'yi"',
				objective = 'Yank container with yi" → go to badge quotes → paste with p',
			},
			{
				lines = { 'config.env = "development"', 'db.host = "localhost"' },
				source = { row = 0, text = "development" },
				target = { row = 1, col = 0, replace = "localhost" },
				instruction = 'Copy "development" and replace "localhost" with it.',
				expected = 'db.host = "development"',
				tool = 'yi"',
				objective = 'Yank development with yi" → go to localhost quotes → paste with p',
			},
			{
				lines = { '<a href="page1.html">', '<a href="page2.html">' },
				source = { row = 0, text = "page1.html" },
				target = { row = 1, col = 0, replace = "page2.html" },
				instruction = 'Copy "page1.html" and replace "page2.html" with it.',
				expected = '<a href="page1.html">',
				tool = 'yi"',
				objective = 'Yank page1.html with yi" → go to page2.html quotes → paste with p',
			},
			{
				lines = { 'import "react"', 'import "vue"' },
				source = { row = 0, text = "react" },
				target = { row = 1, col = 0, replace = "vue" },
				instruction = 'Copy "react" and replace "vue" with it.',
				expected = 'import "react"',
				tool = 'yi"',
				objective = 'Yank react with yi" → go to vue quotes → paste with p',
			},

			-- Yank inside brackets/tags
			{
				lines = { "[apple, banana]", "[cherry, date]" },
				source = { row = 0, text = "apple, banana" },
				target = { row = 1, col = 0, replace = "cherry, date" },
				instruction = "Copy inside brackets from line 1 and replace line 2's bracket content.",
				expected = "[apple, banana]",
				tool = "yi[",
				objective = "Yank inside [ with yi[ → go to next brackets → paste with p",
			},
			{
				lines = { "(function a)", "(function b)" },
				source = { row = 0, text = "function a" },
				target = { row = 1, col = 0, replace = "function b" },
				instruction = "Copy inside parentheses from line 1 and replace line 2's parentheses content.",
				expected = "(function a)",
				tool = "yi(",
				objective = "Yank inside ( with yi( → go to next parentheses → paste with p",
			},
			{
				lines = { "{name: 'John'}", "{name: 'Jane'}" },
				source = { row = 0, text = "name: 'John'" },
				target = { row = 1, col = 0, replace = "name: 'Jane'" },
				instruction = "Copy inside curly braces from line 1 and replace line 2's brace content.",
				expected = "{name: 'John'}",
				tool = "yi{",
				objective = "Yank inside { with yi{ → go to next braces → paste with p",
			},

			-- Line deletion and pasting
			{
				lines = { "// Old comment", "code;", "// Another comment" },
				source = { row = 0, text = "// Old comment" },
				target = { row = 2, col = 0, after = "// Another comment" },
				instruction = "Copy line 1 and paste it after line 3.",
				expected = "code;\n// Another comment\n// Old comment",
				tool = "dd",
				objective = "Cut line 1 with dd → go to line 3 → paste below with p",
			},
			{
				lines = { "FIXME: bug here", "working code", "TODO: add feature" },
				source = { row = 0, text = "FIXME: bug here" },
				target = { row = 2, col = 0, before = "TODO: add feature" },
				instruction = "Copy line 1 and paste it above line 3.",
				expected = "working code\nFIXME: bug here\nTODO: add feature",
				tool = "dd",
				objective = "Cut line 1 with dd → go to line 3 → paste above with P",
			},

			-- Character-level operations
			{
				lines = { "Hello world...", "Goodbye world..." },
				source = { row = 0, text = "Hello" },
				target = { row = 1, col = 0, replace = "Goodbye" },
				instruction = "Copy 'Hello' and replace 'Goodbye' with it.",
				expected = "Hello world...",
				tool = "y5l",
				objective = "Yank Hello with y5l → go to Goodbye → paste with p",
			},
			{
				lines = { "const API_KEY = 123", "const SECRET = 456" },
				source = { row = 0, text = "123" },
				target = { row = 1, col = 0, replace = "456" },
				instruction = "Copy '123' and replace '456' with it.",
				expected = "const SECRET = 123",
				tool = "y3l",
				objective = "Yank 123 with y3l → go to 456 → paste with p",
			},

			-- Multi-line yank
			{
				lines = { "line one", "line two", "line three", "line four" },
				source = { row = 0, text = "line one\nline two" },
				target = { row = 3, col = 0, after = "line four" },
				instruction = "Yank lines 1-2 and paste them after line 4.",
				expected = "line three\nline four\nline one\nline two",
				tool = "2yy",
				objective = "Yank 2 lines with 2yy → go to line 4 → paste below with p",
			},
			{
				lines = { "// Section A", "content A", "// Section B", "content B" },
				source = { row = 0, text = "// Section A\ncontent A" },
				target = { row = 3, col = 0, after = "content B" },
				instruction = "Yank lines 1-2 and paste them after line 4.",
				expected = "// Section B\ncontent B\n// Section A\ncontent A",
				tool = "2yy",
				objective = "Yank 2 lines with 2yy → go to line 4 → paste below with p",
			},
			{
				lines = { "if (x > 0) {", "  return x;", "}", "if (y > 0) {", "  return y;", "}" },
				source = { row = 0, text = "if (x > 0) {\n  return x;\n}" },
				target = { row = 5, col = 0, after = "}" },
				instruction = "Copy lines 1-3 and paste them after the last line.",
				expected = "if (y > 0) {\n  return y;\n}\nif (x > 0) {\n  return x;\n}",
				tool = "3yy",
				objective = "Yank 3 lines with 3yy → go to the end → paste below with p",
			},

			-- Specific registers
			{
				lines = { "important: true", "temp: false", "backup: null" },
				source = { row = 0, text = "important: true" },
				target = { row = 2, col = 0, replace = "backup: null" },
				instruction = 'Copy line 1 into register "a" and replace line 3.',
				expected = "important: true",
				tool = '"ayy',
				objective = 'Yank into register a with "ayy → go to line 3 → paste from register a with "ap',
			},
			{
				lines = { "first item", "second item", "third item" },
				source = { row = 1, text = "second item" },
				target = { row = 2, col = 0, after = "third item" },
				instruction = 'Copy line 2 into register "b" and paste it after line 3.',
				expected = "first item\nthird item\nsecond item",
				tool = '"byy',
				objective = 'Copy into register b with "byy → go to line 3 → paste from register b with "bp',
			},

			-- Paste with count
			{
				lines = { "star", "moon", "sun" },
				source = { row = 0, text = "star" },
				target = { row = 2, col = 0, after = "sun" },
				instruction = "Copy 'star' and paste it 3 times after 'sun'.",
				expected = "moon\nsun star star star",
				tool = "yiw",
				objective = "Yank star with yiw → go to sun → paste 3 times with 3p",
			},
			{
				lines = { "x", "y", "z" },
				source = { row = 1, text = "y" },
				target = { row = 2, col = 0, before = "z" },
				instruction = "Copy 'y' and paste it 2 times above 'z'.",
				expected = "x\ny y\nz",
				tool = "yiw",
				objective = "Yank y with yiw → go to z → paste 2 times above with 2P",
			},
		}

		local max_index = difficulty == "Easy" and 6 or difficulty == "Medium" and 18 or #templates
		local min_index = difficulty == "Hard" and 6 or 1
		local pool = {}
		for i = min_index, math.min(max_index, math.max(min_index, max_index + adaptive)) do
			pool[#pool + 1] = templates[math.max(1, math.min(#templates, i))]
		end
		local template = pick_fresh("ruler", pool, function(item)
			return table.concat(item.lines, "\n") .. item.instruction
		end)

		-- Build the full document
		local context_header = {
			"📏 RULER MISSION: Yank & Paste Mastery",
			template.instruction,
			"Use the suggested tool: " .. template.tool,
			"",
		}

		local lines = {}
		for _, line in ipairs(context_header) do
			lines[#lines + 1] = line
		end
		for _, line in ipairs(template.lines) do
			lines[#lines + 1] = line
		end

		local source_row = template.source.row + #context_header
		local target_row = template.target.row + #context_header
		local target_col = template.target.col
		local cursor_row = source_row

		return {
			lines = lines,
			target_row = target_row,
			target_col = target_col,
			target_len = #template.source.text,
			cursor_row = source_row,
			cursor_col = template.source.row > 0
					and find_col(template.lines[template.source.row + 1], template.source.text)
				or 0,
			objective = template.objective or template.instruction,
			hint = "Suggested tool: " .. template.tool,
			expected_result = template.expected,
			instruction = template.instruction,
			tool = template.tool,
			editable = true,
			source = template.source,
			target = template.target,
		}
	end,
	check_victory = function(buf, state)
		if not vim.api.nvim_buf_is_valid(buf) then
			return false
		end
		-- Check if the paste operation produced the expected result
		local target_line = vim.api.nvim_buf_get_lines(buf, state.target_row, state.target_row + 1, false)
		if not target_line or #target_line == 0 then
			return false
		end

		local actual = trim(target_line[1])
		local expected = state.expected_result

		-- For multi-line expectations, check all affected lines
		if expected:find("\n") then
			local expected_lines = vim.split(expected, "\n")
			local actual_lines =
				vim.api.nvim_buf_get_lines(buf, state.target_row, state.target_row + #expected_lines, false)
			if #actual_lines ~= #expected_lines then
				return false
			end
			for i = 1, #expected_lines do
				if trim(actual_lines[i]) ~= trim(expected_lines[i]) then
					return false
				end
			end
			return true
		end

		return actual == expected
	end,
	setup_blockers = function(buf, state, flash)
		if state.difficulty ~= "Hard" then
			return
		end
		-- In Hard mode, block destructive operations that bypass the intended tool
		for _, key in ipairs({ "d", "D", "x", "X", "c", "C", "s", "S" }) do
			block_key(buf, key, "Destructive edits are disabled. Use the suggested yank/paste tool.", flash)
		end
	end,
}

-- ============================================================
-- PUBLIC API
-- ============================================================

function M.spawn(game, difficulty, context)
	local id = (game or ""):lower()
	local mod = registry[id]
	if not mod then
		error("Unknown VimMaster game: " .. tostring(game))
	end

	local state = with_header(mod.name, mod.spawn(difficulty, context or {}), context or {})
	state.game = id
	state.name = mod.name
	state.difficulty = difficulty
	return state
end

function M.get_victory_event(game)
	local id = (game or ""):lower()
	return (registry[id] and registry[id].event) or "CursorMoved"
end

function M.check_victory(game, buf, state)
	local id = (game or ""):lower()
	local mod = registry[id]
	if not mod then
		return false
	end
	local ok, result = pcall(mod.check_victory, buf, state)
	return ok and result
end

function M.setup_blockers(game, buf, ns, state, flash)
	local id = (game or ""):lower()
	local mod = registry[id]
	if not mod then
		return
	end

	-- Highlight target
	local row = state.target_row or 0
	local col = state.target_col or 0
	local len = math.max(1, state.target_len or 1)

	pcall(function()
		vim.api.nvim_buf_set_extmark(buf, ns, row, col, {
			end_row = row,
			end_col = col + len,
			hl_group = "IncSearch",
			virt_text = { { " ← TARGET", "WarningMsg" } },
			virt_text_pos = "eol",
			priority = 250,
		})
	end)

	-- Highlight source for Ruler game
	if state.source and state.cursor_row then
		pcall(function()
			vim.api.nvim_buf_set_extmark(buf, ns, state.cursor_row, state.cursor_col, {
				end_row = state.cursor_row,
				end_col = state.cursor_col + #(state.source.text or ""),
				hl_group = "Search",
				virt_text = { { " ← SOURCE", "MoreMsg" } },
				virt_text_pos = "eol",
				priority = 251,
			})
		end)
	end

	if mod.setup_blockers then
		mod.setup_blockers(buf, state, flash)
	end
end

function M.get_game_list()
	local list = {}
	for id, mod in pairs(registry) do
		list[#list + 1] = {
			id = id,
			name = mod.name,
		}
	end
	table.sort(list, function(a, b)
		return a.name < b.name
	end)
	return list
end

return M
