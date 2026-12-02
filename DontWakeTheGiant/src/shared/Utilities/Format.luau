--!strict
-- Small formatting helpers shared by UI and server messages.

local Format = {}

-- 1234 -> "1,234"; 15300 -> "15.3K" when compact.
function Format.Number(n: number, compact: boolean?): string
	n = math.floor(n + 0.5)
	if compact and math.abs(n) >= 10000 then
		local suffixes = { "K", "M", "B", "T" }
		local i = 0
		local v = n
		while math.abs(v) >= 1000 and i < #suffixes do
			v /= 1000
			i += 1
		end
		return string.format("%.1f%s", v, suffixes[i])
	end
	local s = tostring(math.abs(n))
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	if out:sub(1, 1) == "," then
		out = out:sub(2)
	end
	return (n < 0 and "-" or "") .. out
end

function Format.Time(seconds: number): string
	seconds = math.max(0, math.floor(seconds))
	return string.format("%d:%02d", seconds // 60, seconds % 60)
end

return Format
