// MAXIX ULTIMATE IW6 (beta) - Multiplayer Gametype Loader
// Auto-loads scripts/mp/maxix/mp_menu.gsc ONLY in Multiplayer modes.
// Keeps data/scripts/mp/ clean so Extinction (aliens) NEVER crashes!

init()
{
    scripts\mp\maxix\mp_menu::init();
}
