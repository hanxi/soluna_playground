local render = require "soluna.render"
local matext = require "soluna.material.ext"
local ring = require "playground.material.ring"

local ctx = ...
ring.set_material_id(ctx.id)

local inst_buffer = render.buffer {
	type = "vertex",
	label = "playground-ring-instance",
	size = ring.instance_size * ctx.settings.draw_instance,
}
local bindings = render.bindings()
bindings:vbuffer(0, inst_buffer)
bindings:view(0, ctx.views.storage)

return {
	name = "ring",
	cobj = matext.new {
		id = ctx.id,
		instance_size = ring.instance_size,
		inst_buffer = inst_buffer,
		transient_buffer = ctx.transient_buffer,
		bindings = bindings,
		uniform_slot = 0,
		sr_buffer = ctx.sr_buffer,
		hooks = ring.hooks,
		label = "playground-ring-pipeline",
	},
}
