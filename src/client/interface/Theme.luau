--!strict

local color = Color3.fromHex
return table.freeze({
	ink = color("272623"), onSage = color("292219"), dark = color("302F2C"), darker = color("222320"), sage = color("C3AA82"),
	wood = color("51423A"), terracotta = color("B28664"), cream = color("E2D5BC"),
	paper = color("F7F4EE"), canvas = color("EBE7DE"), panel = color("E1DBCE"),
	line = color("CBC2B1"), subtle = color("625B50"), onDark = color("FCF8EF"),
	warning = color("744A30"), error = color("793E34"), muted = color("DCD6CA"),
	display = Enum.Font.Garamond, body = Enum.Font.Gotham, strong = Enum.Font.GothamBold,
	size = table.freeze({ title = 34, heading = 23, body = 15, secondary = 13, navigation = 14 }),
	space = table.freeze({ xs = 6, sm = 10, md = 14, lg = 20, xl = 28 }),
	hit = 44,
})
