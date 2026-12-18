-- Whole rows only. Each page repeats the heading of its first group.
local M = { row = 36, heading = 18, gap = 6, navigation = 28 }

function M.layout(entries, height, anchor)
	local row = M.row + M.gap
	local heading = M.heading + M.gap
	local nav = M.navigation + M.gap
	local function split(limit, captions)
		local starts, page = { 1 }, 1
		local used, group = -M.gap, nil
		for i, item in ipairs(entries) do
			local extra = captions and item.group ~= group and heading or 0
			if i > 1 and used + extra + row > limit then
				starts[#starts + 1] = i
				used = -M.gap
				extra = captions and heading or 0
			end
			used = used + extra + row
			group = item.group
			if i == anchor then
				page = #starts
			end
		end
		return starts, page
	end

	local captions = height >= M.row + heading
	local starts, page = split(height, captions)
	local navigation = #starts > 1 and height >= M.row + nav
	if navigation then
		captions = height >= M.row + nav + heading
		starts, page = split(height - nav, captions)
	end
	return {
		first = starts[page],
		last = height < M.row and 0 or (starts[page + 1] or #entries + 1) - 1,
		previous = starts[page - 1],
		next = starts[page + 1],
		page = page,
		count = #starts,
		captions = captions,
		navigation = navigation,
	}
end

return M
