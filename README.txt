Put your .ogg or .mp3 files in Interface\AddOns\Jukebobber_UserSounds\ (separate from Jukebobber so addon updates don't overwrite them).
Register them in-game via Settings -> Custom sounds -> Add Sound, or /juke addsound "My Sound" mysound.ogg.
Registrations and sound selections are saved in JukebobberDB (WTF\Account\<Account>\SavedVariables\Jukebobber.lua), which is never replaced on addon update.
Restart WoW fully after adding new audio files; /reload does not detect new files.
