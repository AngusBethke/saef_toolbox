/*
	Moved to saef_toolbox from the SAEF Mission Framework (Scripts\Utility\Invincible.sqf).
*/

/*
	Invincible.sqf
	Description: Make Player Local to Script Execution Invincible
*/

params [["_makeInvincible", true, [true]]];

_invincible = !_makeInvincible;

player allowDamage _invincible;