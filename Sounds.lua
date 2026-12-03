-- Your own sounds for Jukebobber.
--
-- 1. Put .ogg or .mp3 files in the "CustomSounds" folder inside Jukebobber.
-- 2. Add one line per file below: ["Name shown in the dropdown"] = PATH .. "file.ogg".
-- 3. Fully restart WoW (new files are NOT picked up by /reload).
--
-- Keep sounds short (a few seconds). Names must be unique.

JukebobberUserSounds = JukebobberUserSounds or {}

local PATH = "Interface\\AddOns\\Jukebobber\\CustomSounds\\"

-- Examples (remove the leading -- and put matching files in the sounds folder):
-- JukebobberUserSounds["My airhorn"]  = PATH .. "airhorn.ogg"
-- JukebobberUserSounds["Sad trombone"] = PATH .. "trombone.mp3"
