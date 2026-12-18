local picker = require "view.svg_picker"

local M = {}

function M.run()
	local entries = {}
	for i = 1, 30 do
		entries[i] = { group = i <= 6 and "icons" or i <= 10 and "assets" or "input" }
	end
	for _, height in ipairs { 36, 69, 70, 93, 94, 112, 200, 400, 556, 600, 1500 } do
		local anchor = 1
		while anchor do
			local page = picker.layout(entries, height, anchor)
			assert(page.first == anchor and page.last >= page.first)
			local used = page.navigation and picker.navigation or -picker.gap
			local group
			for i = page.first, page.last do
				local item = entries[i]
				if page.captions and group ~= item.group then
					used = used + picker.gap + picker.heading
					group = item.group
				end
				used = used + picker.gap + picker.row
				assert(picker.layout(entries, height, i).first == anchor)
			end
			assert(used <= height, "list overlaps the thumbnail strip")
			if page.next then
				assert(page.next == page.last + 1)
				assert(picker.layout(entries, height, page.next).previous == anchor)
			else
				assert(page.last == #entries)
			end
			anchor = page.next
		end
	end
	assert(not picker.layout(entries, 1500, 1).navigation)
	assert(picker.layout(entries, 556, #entries).navigation)
end

return M
