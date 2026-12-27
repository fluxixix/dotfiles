-- full-border
require("full-border"):setup({
	-- Available values: ui.Border.PLAIN, ui.Border.ROUNDED
	type = ui.Border.ROUNDED,
})

-- smart-enter: Enter the child directory, or open the file
require("smart-enter"):setup({
	open_multi = true,
})

-- git
th.git = th.git or {}
th.git.modified = ui.Style():fg("blue")
th.git.deleted = ui.Style():fg("red"):bold()
th.git.modified_sign = "M"
th.git.deleted_sign = "D"
require("git"):setup()

-- starship
require("starship"):setup()

-- no-status
require("no-status"):setup()
