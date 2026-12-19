--- Plays animated pictures (gif, webp) in the preview pane: ffmpeg splits the picture into frames
--- once (into yazi's cache), then peek cycles through them until yazi cancels it on the next hover.
local M = {}

local FPS = 10
local MAX_FRAMES = 150

local function frame(dir, n) return dir:join(string.format("%03d.png", n)) end

-- Extracts the frames unless a finished set is cached; returns the folder and the frame count.
local function extract(job)
	local cache = ya.file_cache(job)
	if not cache then
		return nil, nil, Err("no cache for this file")
	end
	local dir = Url(tostring(cache) .. ".frames")
	local done = dir:join("count")

	local count
	if fs.cha(done) then
		local f = io.open(tostring(done))
		count = f and tonumber(f:read("*l"))
		if f then f:close() end
		if count and count > 0 then
			return dir, count
		end
	end

	fs.create("dir_all", dir)
	-- stylua: ignore
	local out, err = Command("ffmpeg"):arg({
		"-v", "error", "-y", "-i", tostring(job.file.path),
		"-vf", string.format(
			"fps=%d,scale='min(%d,iw)':'min(%d,ih)':force_original_aspect_ratio=decrease",
			FPS, rt.preview.max_width, rt.preview.max_height
		),
		"-frames:v", MAX_FRAMES, "-start_number", 1,
		tostring(dir:join("%03d.png")),
	}):stderr(Command.PIPED):output()
	if not out then
		return nil, nil, Err("Failed to start `ffmpeg`: %s", err)
	elseif not out.status.success then
		return nil, nil, Err("ffmpeg failed: %s", out.stderr)
	end

	count = 0
	while fs.cha(frame(dir, count + 1)) do
		count = count + 1
	end
	if count == 0 then
		return nil, nil, Err("ffmpeg made no frames")
	end
	local f = io.open(tostring(done), "w")
	if f then
		f:write(count, "\n")
		f:close()
	end
	return dir, count
end

function M:peek(job)
	local dir, count, err = extract(job)
	if not dir then
		return ya.preview_widget(job, err)
	end

	local _, e = ya.image_show(frame(dir, 1), job.area)
	ya.preview_widget(job, e)
	if e or count == 1 then
		return
	end

	local n, delay = 1, 1 / FPS
	while true do
		local start = ya.time()
		n = n % count + 1
		ya.image_show(frame(dir, n), job.area)
		ya.sleep(math.max(0, delay - (ya.time() - start)))
	end
end

function M:seek() end

return M
