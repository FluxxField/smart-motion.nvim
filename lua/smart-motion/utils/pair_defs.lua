local input = require("smart-motion.core.input")
local key_help = require("smart-motion.core.key_help")
local log = require("smart-motion.core.log")

local M = {}

--- Padding convention for surround operations.
--- Set via config: surround_pad = "opening" | "closing" | false
--- "opening" (default): opening chars (e.g. `(`) add padding → `( word )`
--- "closing": closing chars (e.g. `)`) add padding → `( word )`
--- false: no padding ever
M.pad_convention = "opening"

--- Delimiter pair definitions.
--- @type table<string, string>
M.PAIRS = {
	["("] = ")",
	["{"] = "}",
	["["] = "]",
	["<"] = ">",
	['"'] = '"',
	["'"] = "'",
	["`"] = "`",
}

--- Closing char → opening char aliases for asymmetric pairs.
--- @type table<string, string>
M.ALIASES = {
	[")"] = "(",
	["}"] = "{",
	["]"] = "[",
	[">"] = "<",
	-- Vim's names for them, as in dib and diB
	b = "(",
	B = "{",
}

--- Every character that is a delimiter. While labels show, these mean the pair or word at the cursor.
M.DELIMITERS = "()[]{}<>\"'`"

--- The pair `ds` last removed, for `gzp`
--- @type { open: string, close: string }|nil
M.last_removed = nil

--- Special pair types that require a name prompt.
--- @type table<string, { type: string, prompt: string }>
M.SPECIAL_PAIRS = {
	t = { type = "tag", prompt = "Tag: " },
	f = { type = "function_call", prompt = "Function: " },
}

--- Builds open/close text for a special pair given a user-supplied name.
--- @param special_type string "tag" or "function_call"
--- @param name string The tag name or function name
--- @return { open: string, close: string, pad: boolean }|nil
function M.build_special_pair(special_type, name)
	if not name or name == "" then
		return nil
	end
	if special_type == "tag" then
		-- People also type the brackets
		local tag = name:gsub("^<", ""):gsub(">$", "")
		return { open = "<" .. tag .. ">", close = "</" .. (tag:match("^%S+") or "") .. ">", pad = false }
	elseif special_type == "function_call" then
		return { open = name .. "(", close = ")", pad = false }
	end
	return nil
end

--- Returns the open/close pair for any delimiter character.
--- Padding is determined by pad_convention and whether the char is asymmetric.
--- Symmetric pairs (quotes) never pad.
--- For special chars (t, f), returns a special result with a prompt field.
--- @param char string A single open or close delimiter character
--- @return { open: string, close: string, pad: boolean, special?: string, prompt?: string }|nil
function M.get_pair(char)
	-- Special pair types that need a name prompt
	if M.SPECIAL_PAIRS[char] then
		local special = M.SPECIAL_PAIRS[char]
		return { special = special.type, prompt = special.prompt }
	end

	local is_opening = M.PAIRS[char] ~= nil
	local is_closing = M.ALIASES[char] ~= nil

	local open, close
	if is_opening then
		open = char
		close = M.PAIRS[char]
	elseif is_closing then
		open = M.ALIASES[char]
		close = M.PAIRS[open]
	else
		return nil
	end

	-- Symmetric pairs (quotes) never pad
	local is_asymmetric = open ~= close
	local pad = false
	if is_asymmetric and M.pad_convention == "opening" then
		pad = is_opening
	elseif is_asymmetric and M.pad_convention == "closing" then
		pad = is_closing
	end

	return { open = open, close = close, pad = pad }
end

--- The text to put before and after what is surrounded.
--- @param pair { open: string, close: string, pad: boolean }
--- @return string open_text
--- @return string close_text
function M.texts(pair)
	if pair.pad then
		return pair.open .. " ", " " .. pair.close
	end
	return pair.open, pair.close
end

--- The keys for a pair, each with how a word looks in it.
--- @return SmartMotionKeyHelpItem[]
local function pair_keys()
	local items = {}
	for _, chars in ipairs({ M.PAIRS, M.ALIASES, M.SPECIAL_PAIRS }) do
		for char in pairs(chars) do
			local pair = M.get_pair(char)
			if pair.special then
				pair = M.build_special_pair(pair.special, "name")
			end
			local open_text, close_text = M.texts(pair)
			table.insert(items, { key = char, label = open_text .. "word" .. close_text })
		end
	end
	return key_help.sort(items)
end

--- @return { open: string, close: string, pad: boolean }|nil
local function read_pair()
	local char
	-- Enter picks a target, so it can still arrive when the only target was picked without it
	repeat
		char = key_help.read("surround with", pair_keys)
	until char ~= input.ENTER
	if not char or char == input.ESC then
		return nil
	end

	local pair = M.get_pair(char)
	if not pair then
		log.debug("surround: invalid pair character '" .. char .. "'")
		return nil
	end

	if pair.special then
		local ok, name = pcall(vim.fn.input, pair.prompt)
		return ok and M.build_special_pair(pair.special, name) or nil
	end

	return pair
end

--- Ask the user for a pair: a delimiter character, then a name if it is a tag or function.
--- `.` uses the answer from the first time.
--- @param motion_state? SmartMotionMotionState
--- @return { open: string, close: string, pad: boolean }|nil Nil when cancelled or not a pair
function M.ask(motion_state)
	if motion_state and motion_state.is_repeating and motion_state.surround_pair then
		return motion_state.surround_pair
	end

	local pair = read_pair()
	if motion_state then
		motion_state.surround_pair = pair
	end
	return pair
end

return M
