local log = require("smart-motion.core.log")

---@class SmartMotion.collectors.Treesitter: SmartMotionCollectorModuleEntry
local M = {}

--- Recursively walks a treesitter node tree and collects nodes matching the given types.
--- The root is the file and never a match: in Python it has the type that is a module in Ruby.
--- @param node TSNode
--- @param node_types string[]
--- @param results TSNode[]
local function walk_tree(node, node_types, results)
	if node:parent() and vim.tbl_contains(node_types, node:type()) then
		table.insert(results, node)
	end

	for child in node:iter_children() do
		walk_tree(child, node_types, results)
	end
end

--- For `ts_class_definitions`: types that also name a type without defining it. Each returns what
--- to take, its body and the node that ends it if that is another one, or nothing.
--- @type table<string, fun(node: TSNode): TSNode?, TSNode?, TSNode?>
local DEFINITIONS = {
	-- C
	struct_specifier = function(node)
		local body = node:field("body")[1]
		if body then
			local parent = node:parent()
			if parent and parent:type() == "type_definition" then
				return parent, body
			end
			local after = node:next_sibling()
			return node, body, after and after:type() == ";" and after or nil
		end
	end,
	-- Go
	type_spec = function(node)
		local kind = node:field("type")[1]
		local body
		if kind:type() == "struct_type" then
			body = kind:named_child(0)
		elseif kind:type() == "interface_type" then
			body = kind
		else
			return
		end
		-- `type A struct{}` takes the keyword along, one spec of a `type ( ... )` group does not
		local parent = node:parent()
		local keyword_and_spec = parent and parent:child(1)
		return keyword_and_spec and keyword_and_spec:id() == node:id() and parent or node, body
	end,
}

--- The node's range, inside the buffer.
--- @param node TSNode
--- @param bufnr integer
--- @param last? TSNode Where the range ends, if not with the node
--- @return integer, integer, integer, integer
local function node_range(node, bufnr, last)
	local start_row, start_col = node:start()
	local end_row, end_col = (last or node):end_()

	-- A node can end at the start of the line after the last one
	local line_count = vim.api.nvim_buf_line_count(bufnr)
	if end_row >= line_count then
		end_row = line_count - 1
		end_col = #vim.api.nvim_buf_get_lines(bufnr, end_row, end_row + 1, false)[1]
	end
	return start_row, start_col, end_row, end_col
end

--- Yields a single treesitter node as a target.
--- @param node TSNode
--- @param bufnr integer
--- @param extra_metadata? table
--- @param last? TSNode See node_range
local function yield_node(node, bufnr, extra_metadata, last)
	local start_row, start_col, end_row, end_col = node_range(node, bufnr, last)
	local text = vim.api.nvim_buf_get_text(bufnr, start_row, start_col, end_row, end_col, {})

	coroutine.yield({
		text = table.concat(text, "\n"),
		start_pos = { row = start_row, col = start_col },
		end_pos = { row = end_row, col = end_col },
		type = "treesitter",
		metadata = vim.tbl_extend("force", { node_type = node:type() }, extra_metadata or {}),
	})
end

--- The body of a function or class.
--- @param node TSNode
--- @return TSNode?
local function body_of(node)
	local body = node:field("body")[1]
	if body then
		return body
	end
	-- Vim script has the node but no field
	for child in node:iter_children() do
		if child:type() == "body" then
			return child
		end
	end
end

--- Yields what is inside a body, without braces.
--- @param node TSNode The function or class
--- @param body_node TSNode
--- @param bufnr integer
local function yield_inner_body(node, body_node, bufnr)
	local sr, sc, er, ec = node_range(body_node, bufnr)
	-- Trim brace delimiters if present. A Go interface has its keyword before the brace.
	local first = body_node:child(body_node:type() == "interface_type" and 1 or 0)
	local last = body_node:child(body_node:child_count() - 1)
	if first and last and first:type() == "{" and last:type() == "}" then
		_, _, sr, sc = first:range() -- end of "{"
		er, ec = last:range()        -- start of "}"
	elseif ec == 0 and er > sr then
		-- Leave the line break before what closes it, like `endfunction`
		er = er - 1
		ec = #vim.api.nvim_buf_get_lines(bufnr, er, er + 1, false)[1]
	end
	coroutine.yield({
		text = table.concat(vim.api.nvim_buf_get_text(bufnr, sr, sc, er, ec, {}), "\n"),
		start_pos = { row = sr, col = sc },
		end_pos = { row = er, col = ec },
		type = "treesitter",
		metadata = { node_type = node:type(), inner = true },
	})
end

--- Gets all named children of a node.
--- @param node TSNode
--- @return TSNode[]
local function get_named_children(node)
	local children = {}
	for child in node:iter_children() do
		if child:named() then
			table.insert(children, child)
		end
	end
	return children
end

--- Collects treesitter nodes as targets.
--- Supports two modes via motion_state:
---   ts_query: raw treesitter query string (language-specific)
---   ts_node_types: list of node type strings to match by walking the tree
--- @return thread A coroutine generator yielding target-like objects
function M.run()
	return coroutine.create(function(ctx, cfg, motion_state)
		local bufnr = ctx.bufnr

		local ok, parser = pcall(vim.treesitter.get_parser, bufnr)
		if not ok or not parser then
			log.debug("Treesitter parser not available for buffer " .. tostring(bufnr))
			return
		end

		local trees = parser:parse()
		if not trees or not trees[1] then
			log.debug("Treesitter failed to parse buffer")
			return
		end

		local root = trees[1]:root()
		local lang = parser:lang()

		-- Mode 1: Raw treesitter query
		if motion_state.ts_query then
			local query_ok, query = pcall(vim.treesitter.query.parse, lang, motion_state.ts_query)
			if not query_ok or not query then
				log.debug(
					"Failed to parse treesitter query for lang '" .. lang .. "': " .. tostring(motion_state.ts_query)
				)
				return
			end

			for id, node in query:iter_captures(root, bufnr) do
				yield_node(node, bufnr, { capture_name = query.captures[id] })
			end

			return
		end

		-- Mode 2: Yield a specific named field from matched nodes (e.g. function "name")
		if motion_state.ts_node_types and motion_state.ts_child_field then
			local nodes = {}
			walk_tree(root, motion_state.ts_node_types, nodes)

			for _, node in ipairs(nodes) do
				local field_nodes = node:field(motion_state.ts_child_field)
				for _, field_node in ipairs(field_nodes) do
					yield_node(field_node, bufnr, {
						parent_type = node:type(),
						field_name = motion_state.ts_child_field,
					})
				end
			end

			return
		end

		-- Mode 3: Yield named children of matched container nodes (e.g. arguments)
		-- When ts_around_separator is true, expands ranges to include trailing/leading separators.
		if motion_state.ts_node_types and motion_state.ts_yield_children then
			local containers = {}
			walk_tree(root, motion_state.ts_node_types, containers)

			for _, container in ipairs(containers) do
				local named_children = get_named_children(container)

				for i, child in ipairs(named_children) do
					local sr, sc, er, ec = child:range()

					-- Expand range to include separators (commas, whitespace) for "around" semantics
					if motion_state.ts_around_separator and #named_children > 1 then
						local is_last = (i == #named_children)
						if not is_last then
							-- Include trailing separator: extend end to start of next named child
							local next_child = named_children[i + 1]
							local nsr, nsc = next_child:range()
							er = nsr
							ec = nsc
						else
							-- Last child: include leading separator from end of previous named child
							local prev_child = named_children[i - 1]
							local _, _, per, pec = prev_child:range()
							sr = per
							sc = pec
						end
					end

					local text = vim.api.nvim_buf_get_text(bufnr, sr, sc, er, ec, {})

					coroutine.yield({
						text = table.concat(text, "\n"),
						start_pos = { row = sr, col = sc },
						end_pos = { row = er, col = ec },
						type = "treesitter",
						metadata = {
							node_type = child:type(),
							parent_type = container:type(),
							child_index = i,
							child_count = #named_children,
						},
					})
				end
			end

			return
		end

		-- Mode 4: Plain node type matching (language-agnostic)
		if motion_state.ts_node_types then
			local nodes = {}
			walk_tree(root, motion_state.ts_node_types, nodes)

			for _, node in ipairs(nodes) do
				local target, body, last = node, nil, nil
				local definition = motion_state.ts_class_definitions and DEFINITIONS[node:type()]
				if definition then
					target, body, last = definition(node)
				elseif motion_state.ts_inner_body then
					body = body_of(node)
				end

				if not motion_state.ts_inner_body then
					if target then
						yield_node(target, bufnr, nil, last)
					end
				elseif body then
					-- Without a body there is no inside
					yield_inner_body(target --[[@as TSNode]], body, bufnr)
				end
			end

			return
		end

		log.debug("Treesitter collector: no ts_query or ts_node_types specified in motion_state")
	end)
end

M.metadata = {
	label = "Treesitter Collector",
	description = "Collects targets from treesitter nodes matching a query or node types",
}

return M
