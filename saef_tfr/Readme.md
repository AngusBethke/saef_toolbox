# SAEF Task Force Radio Toolset
Provides useful functions for interacting with Task Force Radio

## Functions:
1. Catch distribution event handler - registers a new TFAR event handler to catch when the radio assignment has finished (this is so that we can override the radios if needed).
```
[] call RS_TFR_fnc_Catch_OnRadiosReceived;
```

2. Backpack On Chest fix - replaces `zade_boc_fnc_pasteRadioSettings` (Backpack On Chest 1.2), which passes a long range radio's settings to TFAR 1.0 in the old format. Without it, moving a radio backpack from chest to back is a script error and the radio loses its frequencies. Nothing to call.
