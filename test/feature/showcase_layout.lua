-- Card placement and scrolling use the same dimensions.
return function(width, height)
	local padding = width < 880 and 12 or 32
	local w = math.max(0, math.min(width - 2 * padding, 1136))
	local columns = w >= 816 and 3 or w >= 552 and 2 or 1
	local page = {
		width = w, columns = columns, row = w >= 760, gap = 24,
		cards = 270, toggle = columns == 3 and 270 or 220,
		select = w >= 760 and 250 or 320, composition = 230,
	}
	-- Heading, description, then the first row of cards.
	local h = 38 + page.gap + 24 + page.gap + page.cards
	if columns == 1 then h = h + page.gap + page.cards end
	if columns < 3 then h = h + page.gap + page.toggle end
	h = h + page.gap + page.select
	if not page.row then h = h + page.gap + page.composition end

	page.height = h
	page.x = (width - w) / 2
	page.y = math.max(padding, (height - h) / 2)
	page.limit = math.max(0, h + 2 * padding - height)
	return page
end
