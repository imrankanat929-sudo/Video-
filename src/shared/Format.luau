local Format = {}

local SUFFIX = { "", "K", "M", "B", "T", "Qa", "Qi" }

function Format.short(n: number): string
	if n < 1000 then
		return tostring(math.floor(n))
	end
	local i = math.min(math.floor(math.log10(n) / 3), #SUFFIX - 1)
	local v = n / 1000 ^ i
	if v >= 1000 and i < #SUFFIX - 1 then
		v /= 1000
		i += 1
	end
	-- усечение, а не округление: 999.9K не должно показываться как 1000K
	local digits = if v >= 100 then 0 elseif v >= 10 then 1 else 2
	local p = 10 ^ digits
	local s = string.format("%." .. digits .. "f", math.floor(v * p + 1e-6) / p)
	if digits > 0 then
		s = s:gsub("0+$", ""):gsub("%.$", "")
	end
	return s .. SUFFIX[i + 1]
end

function Format.money(n: number): string
	return "$" .. Format.short(n)
end

function Format.time(sec: number): string
	local s = math.max(0, math.ceil(sec))
	return string.format("%d:%02d", s // 60, s % 60)
end

function Format.percent(p: number): string
	local v = p * 100
	return if v >= 10 then string.format("%.0f%%", v) elseif v >= 1 then string.format("%.1f%%", v) else string.format("%.2f%%", v)
end

return Format
