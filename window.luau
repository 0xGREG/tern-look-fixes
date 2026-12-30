-- Background image behind Tern's panes, set from the palette ("Background image: …").
-- The manifest stylesheets are the rest of the plugin's behavior.
--
-- Tern's CSS loads `data:` images but not `file:` URLs, so the image is embedded in a
-- stylesheet. The original is scaled to at most CACHE_WIDTH px wide once (Windows'
-- System.Drawing, through PowerShell) and cached, which keeps the sheet small and the
-- picture sharp. A dark layer over it, `dim` percent opaque, keeps text readable.

local SHEET = "background"
local KEY_PATH = "background.path"
local KEY_DIM = "background.dim"
local DEFAULT_DIM = 80
local DIM_STEP = 5
local DIM_MIN = 30
local DIM_MAX = 95
local CACHE_WIDTH = 2560
-- The dark-github theme's background, so text over the image keeps the theme's contrast.
local OVERLAY_RGB = "13, 17, 23"

local SCALE_SCRIPT = [[
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$src = [System.Drawing.Image]::FromFile($env:TLF_SRC)
try {
	$w = [Math]::Min($src.Width, [int]$env:TLF_WIDTH)
	$h = [int][Math]::Round($src.Height * $w / $src.Width)
	$bmp = New-Object System.Drawing.Bitmap $w, $h
	$g = [System.Drawing.Graphics]::FromImage($bmp)
	$g.InterpolationMode = 'HighQualityBicubic'
	$g.PixelOffsetMode = 'HighQuality'
	$g.DrawImage($src, 0, 0, $w, $h)
	$g.Dispose()
	$jpeg = [System.Drawing.Imaging.ImageCodecInfo]::GetImageEncoders() | Where-Object { $_.MimeType -eq 'image/jpeg' }
	$params = New-Object System.Drawing.Imaging.EncoderParameters 1
	$params.Param[0] = New-Object System.Drawing.Imaging.EncoderParameter ([System.Drawing.Imaging.Encoder]::Quality), ([long]88)
	New-Item -ItemType Directory -Force -Path (Split-Path $env:TLF_DST) | Out-Null
	$bmp.Save($env:TLF_DST, $jpeg, $params)
	$bmp.Dispose()
} finally {
	$src.Dispose()
}
]]

local function cachePath(): string
	local base = tern.getenv("LOCALAPPDATA") or ((tern.getenv("HOME") or ".") .. "/.cache")
	return base .. "/Tern/tern-look-fixes/background.jpg"
end

local function dim(): number
	local value = tern.kv.get(KEY_DIM)
	if type(value) == "number" then
		return value
	end
	return DEFAULT_DIM
end

local function sheet(b64: string, percent: number): string
	local layer = string.format("rgba(%s, %.2f)", OVERLAY_RGB, percent / 100)
	return table.concat({
		"main#panel {",
		"	background-image: linear-gradient(" .. layer .. ", " .. layer .. "),",
		'		url("data:image/jpeg;base64,' .. b64 .. '") !important;',
		"	background-size: cover !important;",
		"	background-position: center !important;",
		"}",
		-- The layers between the window and the transcript or terminal grid paint the
		-- theme background; clear them so the image shows through. Floating panes
		-- (picture in picture, peeks, inbox answers) sit over other panes, not over the
		-- image, so they keep Tern's opaque background.
		".tn-stage, section.tn-pane:not(.pip, .glimpse, .summoned),",
		"section.tn-pane:not(.pip, .glimpse, .summoned) :is(.tn-body, .tv, .tv-blocks, .tv-block, .tv-grid) {",
		"	background: transparent !important;",
		"}",
	}, "\n")
end

-- Installs the sheet from the cached image; false when there is no cached image.
local function apply(): boolean
	local path = cachePath()
	if not tern.fs.exists(path) then
		return false
	end
	tern.css(SHEET, sheet(tern.base64.encode(tern.fs.read(path)), dim()))
	return true
end

local function clear()
	tern.css(SHEET, "")
end

-- Scales `source` into the cache, then calls `done(err)` (nil on success).
local function cache(source: string, done: (err: string?, cx: any) -> ())
	tern.process.run(
		{ "powershell.exe", "-NoProfile", "-NonInteractive", "-Command", SCALE_SCRIPT },
		{
			env = { TLF_SRC = source, TLF_DST = cachePath(), TLF_WIDTH = tostring(CACHE_WIDTH) },
			timeout_ms = 30000,
		},
		function(result, cx)
			if result.status == 0 then
				done(nil, cx)
			else
				local message = result.stderr:match("[^\r\n]+") or ("exit " .. result.status)
				done(message, cx)
			end
		end
	)
end

local function normalize(text: string): string
	local path = text:match("^%s*(.-)%s*$") or ""
	path = path:gsub('^"(.*)"$', "%1"):gsub("^'(.*)'$", "%1")
	if path:sub(1, 1) == "~" then
		path = (tern.getenv("USERPROFILE") or tern.getenv("HOME") or "~") .. path:sub(2)
	end
	return path
end

local function hasImage(): boolean
	return tern.kv.get(KEY_PATH) ~= nil
end

local function setDim(cx, delta: number)
	local percent = math.clamp(dim() + delta, DIM_MIN, DIM_MAX)
	tern.kv.set(KEY_DIM, percent)
	apply()
	cx:toast("info", "Background dimmed to " .. percent .. "%")
end

-- Runs each time the plugin loads in a window: when Tern starts, and on `tern plugin reload`,
-- which drops the sheet this plugin installed.
local function restore()
	local source = tern.kv.get(KEY_PATH)
	if type(source) ~= "string" or apply() then
		return
	end
	-- The cache is gone (cleared, or a new machine): rebuild it from the original.
	cache(source, function(err, cx)
		if err then
			if cx then
				cx:toast("error", "Background image not loaded", err)
			end
			return
		end
		apply()
	end)
end

restore()

tern.command({
	id = "background-choose",
	title = "Background image: choose…",
	run = function(cx)
		local current = tern.kv.get(KEY_PATH)
		cx:prompt({
			value = type(current) == "string" and current or "",
			placeholder = "Path to a JPEG or PNG image",
			action = "set background",
		}):next(function(text)
			if not text then
				return
			end
			local source = normalize(text)
			if source == "" or not tern.fs.exists(source) then
				cx:toast("error", "No image at that path", source)
				return
			end
			cache(source, function(err, doneCx)
				local toastCx = doneCx or cx
				if err then
					toastCx:toast("error", "Couldn't read that image", err)
					return
				end
				tern.kv.set(KEY_PATH, source)
				apply()
				toastCx:toast("info", "Background image set")
			end)
		end)
	end,
})

tern.command({
	id = "background-darker",
	title = "Background image: darker",
	available = function()
		return hasImage()
	end,
	run = function(cx)
		setDim(cx, DIM_STEP)
	end,
})

tern.command({
	id = "background-lighter",
	title = "Background image: lighter",
	available = function()
		return hasImage()
	end,
	run = function(cx)
		setDim(cx, -DIM_STEP)
	end,
})

tern.command({
	id = "background-off",
	title = "Background image: off",
	available = function()
		return hasImage()
	end,
	run = function(cx)
		tern.kv.set(KEY_PATH, nil)
		clear()
		local path = cachePath()
		if tern.fs.exists(path) then
			tern.fs.remove(path)
		end
		cx:toast("info", "Background image off")
	end,
})
