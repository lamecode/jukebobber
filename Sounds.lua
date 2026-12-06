-- Your own sounds for Jukebobber.
--
-- Recommended (survives addon updates):
-- 1. Put .ogg or .mp3 files in Interface\AddOns\Jukebobber_UserSounds\
-- 2. Register them in-game via Settings -> Custom sounds -> Add Sound,
--    or /juke addsound "My airhorn" airhorn.ogg
--    (Saved to WTF\Account\<Account>\SavedVariables\Jukebobber.lua)
-- 3. Fully restart WoW after adding new audio files (new files are NOT picked up by /reload).
--
-- Alternative: move Jukebobber_UserSounds.toc and Sounds.lua into
-- Interface\AddOns\Jukebobber_UserSounds\ and add entries below.

JukebobberUserSounds = JukebobberUserSounds or {}

local PATH = "Interface\\AddOns\\Jukebobber_UserSounds\\"

-- Examples (remove the leading -- and put matching files in Jukebobber_UserSounds):
-- JukebobberUserSounds["My airhorn"]  = PATH .. "airhorn.ogg"
-- JukebobberUserSounds["Sad trombone"] = PATH .. "trombone.mp3"
