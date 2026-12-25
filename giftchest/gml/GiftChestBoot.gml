// Mistria Gift Chest - boot. Only declarations and registrations run here; the game is still loading.

#macro GIFTCHEST_VERSION "0.1.0"
#macro GIFTCHEST_NAME "giftchest"

function giftchest_register_callbacks() {
    var _rt = giftchest_rt();
    if (_rt.registered) { return; }
    _rt.registered = true;
    mmapi_on("save.game_loaded", giftchest_reset);
    mmapi_on("game.title_entered", giftchest_reset);
    mmapi_register(giftchest_tick);
}

mmapi_mod_declare(GIFTCHEST_NAME, GIFTCHEST_VERSION);
giftchest_register_callbacks();
