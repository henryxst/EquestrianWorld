--!strict

local color = Color3.fromHex
return table.freeze({
	ink = color("23352C"), onSage = color("11190F"), dark = color("344E41"), darker = color("263C33"), sage = color("7D8F69"),
	wood = color("5C4033"), terracotta = color("D4A373"), cream = color("FAEDCD"),
	paper = color("FFF9ED"), canvas = color("F6F0E3"), panel = color("EEE5D1"),
	line = color("CFC4AC"), subtle = color("516052"), onDark = color("FBF4E3"),
	warning = color("693D22"), error = color("793928"), muted = color("E4DDCD"),
	display = Enum.Font.Garamond, body = Enum.Font.Gotham, strong = Enum.Font.GothamBold,
	size = table.freeze({ title = 34, heading = 23, body = 15, secondary = 13, navigation = 14 }),
	space = table.freeze({ xs = 6, sm = 10, md = 14, lg = 20, xl = 28 }),
	hit = 44,
})
