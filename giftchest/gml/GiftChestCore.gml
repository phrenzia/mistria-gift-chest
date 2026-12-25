// Works out today's best gift for everyone you know, and hands it to you. You still give it yourself, so
// the game's own rules (one gift a day, hearts, birthdays, achievements) stay exactly as they are.

function giftchest_rt() {
    if (global[$ "__giftchest"] == undefined) {
        global.__giftchest = {
            registered: false,
            hotkeys: false,
            cfg: undefined,
            tick: 0,
            plan: undefined,       // today's list, see giftchest_plan
            plan_until: 0,
            pick: undefined,       // who gets what, worked out once and kept until something in pick_key changes
            pick_key: "",
            day: undefined,        // the date the "taken" list belongs to
            taken: {},             // person -> gift taken for them today
            book: undefined,
            button: undefined,
            pressed: false,
            gift_for: giftchest_gift_for,      // for other mods: { item, state } or undefined
        };
    }
    return global.__giftchest;
}
function giftchest_reset(_ctx) {
    var _rt = giftchest_rt();
    _rt.plan = undefined;
    _rt.pick_key = "";
    _rt.day = undefined;
    _rt.taken = {};
    _rt.book = undefined;
    _rt.button = undefined;
    _rt.pressed = false;
}

// Settings live in mod_data/giftchest/giftchest.json
function giftchest_cfg() {
    var _rt = giftchest_rt();
    if (_rt.cfg != undefined) { return _rt.cfg; }
    var _src = mmapi_config_read_valid(GIFTCHEST_NAME, 1), _k = _src[$ "gift_key"];
    _rt.cfg = {
        gift_key: (is_string(_k) && mmapi_hotkey_binding_from_name(_k) != undefined) ? _k : "H",
        show_button: mmapi_config_bool(_src, "show_button", true),
        new_gifts_for_holt: mmapi_config_bool(_src, "new_gifts_for_holt", true),
    };
    mmapi_config_write(GIFTCHEST_NAME, 1, _rt.cfg);
    return _rt.cfg;
}

// ---- which gift ----
// Would this person take it at all? The same test the game makes when you hold something out.
function giftchest_accepts(_npc, _item) {
    var _p = ITEM_PROTOTYPES[_item];
    return _p != undefined && _p.giftable && !_p.tags.contains_any_value_from(NPC_PROTOTYPES[_npc].banned_gift_tags);
}
// Heart points, counted the way the game does. A birthday adds the same to every gift, so it's left out.
function giftchest_points(_npc, _item) {
    if ((_item == ItemId.VoidNewt && _npc == NpcId.Juniper) || (_item == ItemId.VoidCake && _npc == NpcId.Eiland)) {
        return 2 * (fiddle_get("misc/gift_giving/hearts/loved") + fiddle_get("misc/gift_giving/hearts/birthday_boost"));
    }
    var _loved = NPC_PROTOTYPES[_npc].loved_gifts.contains(_item);
    var _v = fiddle_get(_loved ? "misc/gift_giving/hearts/loved" : "misc/gift_giving/hearts/liked");
    var _perk = _loved ? Perk.AWayToTheHeart : Perk.AwardWinning;
    if (ARI.perk_active(_perk) && ITEM_PROTOTYPES[_item].recipe != undefined && ITEM_PROTOTYPES[_item].edible) { _v += _v * ARI.perk_value(_perk); }
    return _v;
}
// 0: hand out freely. 1: money and crafting materials, only when nothing else is loved as much. 2: better found the
// normal way: what the museum still wants, and two dishes a story scene listens for.
function giftchest_avoid(_item) {
    static _scene = [string_to_item_id("beet_soup"), string_to_item_id("mont_blanc")], _money = string_to_item_id("animal_currency");
    if (MUSEUM_DATA.museum_items[_item] && !MUSEUM_PROGRESS[_item]) { return 2; }
    if (array_contains(_scene, _item) && !ARI.items_acquired[_item]) { return 2; }
    var _t = ITEM_PROTOTYPES[_item].tags;
    return _item == _money || _t.contains("material") || _t.contains("ingot") || _t.contains("archaeology") ? 1 : 0;
}
// Every gift that's worth the most to someone, without the ones to avoid where there's a choice.
function giftchest_best(_npc) {
    var _p = NPC_PROTOTYPES[_npc], _all = [], _max = 0, _tiers = [[], [], []];
    for (var _i = 0, _n = _p.loved_gifts.count(); _i < _n; _i++) { array_push(_all, _p.loved_gifts.get(_i)); }
    for (var _i = 0, _n = _p.liked_gifts.count(); _i < _n; _i++) { array_push(_all, _p.liked_gifts.get(_i)); }      // a cooking perk can lift these to the top
    // worth four times as much, but only once you've found one yourself
    if (_npc == NpcId.Juniper && ARI.items_acquired[ItemId.VoidNewt]) { array_push(_all, ItemId.VoidNewt); }
    if (_npc == NpcId.Eiland && ARI.items_acquired[ItemId.VoidCake]) { array_push(_all, ItemId.VoidCake); }
    for (var _i = 0; _i < array_length(_all); _i++) { if (giftchest_accepts(_npc, _all[_i])) { _max = max(_max, giftchest_points(_npc, _all[_i])); } }
    for (var _i = 0; _i < array_length(_all); _i++) {
        if (!giftchest_accepts(_npc, _all[_i]) || giftchest_points(_npc, _all[_i]) < _max) { continue; }
        array_push(_tiers[giftchest_avoid(_all[_i])], _all[_i]);
    }
    return array_length(_tiers[0]) > 0 ? _tiers[0] : (array_length(_tiers[1]) > 0 ? _tiers[1] : _tiers[2]);
}
// Giving one person all 30 of their gifts is an achievement, and Holt's list is the easiest. Until it's
// complete, Holt gets something new each day: loved gifts first, then liked ones.
function giftchest_new_for_holt() {
    if (!giftchest_cfg().new_gifts_for_holt) { return undefined; }
    var _late = undefined;
    for (var _k = 0; _k < 2; _k++) {
        var _l = _k == 0 ? NPC_PROTOTYPES[NpcId.Holt].loved_gifts : NPC_PROTOTYPES[NpcId.Holt].liked_gifts;
        for (var _i = 0, _n = _l.count(); _i < _n; _i++) {
            var _it = _l.get(_i);
            if (NPCS[NpcId.Holt].gifts_given.contains(_it) || !giftchest_accepts(NpcId.Holt, _it)) { continue; }
            if (giftchest_avoid(_it) < 2) { return _it; }
            _late = _late ?? _it;
        }
    }
    return _late;
}
// One gift per person, using as few different items as possible so they take up few slots.
function giftchest_choose(_ids) {
    var _pick = {}, _todo = [], _best = [];
    for (var _i = 0; _i < array_length(_ids); _i++) {
        var _own = _ids[_i] == NpcId.Holt ? giftchest_new_for_holt() : undefined;
        if (_own != undefined) { _pick[$ string(_ids[_i])] = _own; continue; }
        var _b = giftchest_best(_ids[_i]);
        if (array_length(_b) > 0) { array_push(_todo, _ids[_i]); array_push(_best, _b); }
    }
    while (array_length(_todo) > 0) {
        var _votes = {}, _top = undefined, _most = 0;
        for (var _i = 0; _i < array_length(_best); _i++) { for (var _j = 0; _j < array_length(_best[_i]); _j++) { var _k = string(_best[_i][_j]); _votes[$ _k] = (_votes[$ _k] ?? 0) + 1; } }
        for (var _i = 0; _i < array_length(_best); _i++) {
            for (var _j = 0; _j < array_length(_best[_i]); _j++) {
                var _it = _best[_i][_j], _v = _votes[$ string(_it)];
                if (_v > _most || (_v == _most && _it < _top)) { _top = _it; _most = _v; }
            }
        }
        var _t2 = [], _b2 = [];
        for (var _i = 0; _i < array_length(_todo); _i++) {
            if (array_contains(_best[_i], _top)) { _pick[$ string(_todo[_i])] = _top; }
            else { array_push(_t2, _todo[_i]); array_push(_b2, _best[_i]); }
        }
        _todo = _t2; _best = _b2;
    }
    return _pick;
}

// ---- today's list ----
// { people: [ { id, item, state, birthday } ], ready, left }
// state: "ready" in the chest, "with you", "given" today, "taken" but no longer with you, "away" not in town
function giftchest_plan(_fresh = false) {
    var _rt = giftchest_rt();
    if (_rt.day != CALENDAR.time) { _rt.day = CALENDAR.time; _rt.taken = {}; _fresh = true; }
    if (!_fresh && _rt.plan != undefined && _rt.tick < _rt.plan_until) { return _rt.plan; }
    var _ids = [], _out = [], _ready = 0, _left = 0, _used = {};
    for (var _i = 0; _i < NpcId.LEN; _i++) {
        if (NPC_PROTOTYPES[_i] != undefined && NPCS[_i] != undefined && npc_is_unlocked(_i) && NPCS[_i].has_met() == true) { array_push(_ids, _i); }
    }
    var _key = string(CALENDAR.time) + ":" + string(_ids) + string(ARI.perk_active(Perk.AWayToTheHeart)) + string(ARI.perk_active(Perk.AwardWinning))
        + string(ARI.items_acquired[ItemId.VoidNewt]) + string(ARI.items_acquired[ItemId.VoidCake]);
    if (_rt.pick_key != _key) { _rt.pick_key = _key; _rt.pick = giftchest_choose(_ids); }
    var _pick = _rt.pick;
    for (var _i = 0; _i < array_length(_ids); _i++) {
        var _id = _ids[_i], _n = NPCS[_id], _took = _rt.taken[$ string(_id)], _it = _took ?? _pick[$ string(_id)];
        if (_it == undefined) { continue; }
        var _state = "ready", _k = string(_it), _lp = _n.location_position;
        if (!_n.gift_flag) { _state = "given"; }
        else if (ARI.inventory.item_id_quantity(_it) > (_used[$ _k] ?? 0)) { _state = "with you"; _used[$ _k] = (_used[$ _k] ?? 0) + 1; }
        else if (_took != undefined) { _state = "taken"; }
        else if (_lp == undefined || location_id_to_string(_lp.location_id) == "aldaria") { _state = "away"; }
        _ready += _state == "ready";
        _left += _state == "ready" || _state == "with you";
        array_push(_out, { id: _id, item: _it, state: _state, birthday: _n.is_birthday() });
    }
    // birthdays on top, then who's still waiting, then the rest
    var _sorted = [], _order = ["ready", "with you", "taken", "given", "away"];
    for (var _b = 0; _b < 2; _b++) {
        for (var _o = 0; _o < 5; _o++) {
            for (var _i = 0; _i < array_length(_out); _i++) { if (_out[_i].birthday == (_b == 0) && _out[_i].state == _order[_o]) { array_push(_sorted, _out[_i]); } }
        }
    }
    _rt.plan = { people: _sorted, ready: _ready, left: _left };
    _rt.plan_until = _rt.tick + 60;
    return _rt.plan;
}
function giftchest_gift_for(_npc) {
    var _p = giftchest_plan().people;
    for (var _i = 0; _i < array_length(_p); _i++) { if (_p[_i].id == _npc) { return { item: _p[_i].item, state: _p[_i].state }; } }
    return undefined;
}

// ---- handing them over ----
// Takes one person's gift, or everyone's. Only what fits: nothing lands on the ground. Returns how many didn't fit.
function giftchest_take(_npc) {
    var _rt = giftchest_rt(), _p = giftchest_plan(true).people, _kinds = [], _who = {}, _missed = 0, _got = 0;
    for (var _i = 0; _i < array_length(_p); _i++) {
        if (_p[_i].state != "ready" || (_npc != undefined && _p[_i].id != _npc)) { continue; }
        var _k = string(_p[_i].item);
        if (_who[$ _k] == undefined) { _who[$ _k] = []; array_push(_kinds, _p[_i].item); }
        array_push(_who[$ _k], _p[_i].id);
    }
    for (var _i = 0; _i < array_length(_kinds); _i++) {
        var _l = _who[$ string(_kinds[_i])], _n = min(array_length(_l), ARI.inventory.room_for_item(new LiveItem(_kinds[_i])));
        _missed += array_length(_l) - _n;
        if (_n <= 0) { continue; }
        ARI.give_item(_kinds[_i], _n, true, false, false);
        for (var _j = 0; _j < _n; _j++) { _rt.taken[$ string(_l[_j])] = _kinds[_i]; }
        _got += _n;
    }
    if (_got > 0) { TANGO.play("SoundEffects/Inventory/ItemPickup"); }
    giftchest_plan(true);
    return _missed;
}

// ---- every frame ----
function giftchest_in_world() { return instance_exists(Game) && instance_exists(obj_ari) && is_world_room(room()) && ARI != undefined && NPCS != undefined; }
function giftchest_tick() {
    var _rt = giftchest_rt();
    _rt.tick++;
    if (!_rt.hotkeys) {
        _rt.hotkeys = true;
        var _b = mmapi_hotkey_binding_from_name(giftchest_cfg().gift_key);
        if (_b != undefined) { mmapi_hotkey_register_binding(_b, giftchest_key); }
    }
    if (giftchest_in_world()) { giftchest_button_step(); }
}
function giftchest_key() {
    if (!giftchest_in_world()) { return; }
    var _b = giftchest_rt().book;
    if (_b != undefined && !_b.close_requested && ANCHOR.open_menus.contains(_b)) { _b.close(); return; }
    giftchest_open();
}
function giftchest_open() {
    if (!giftchest_in_world() || game_paused() || MIST.is_running() || ANCHOR.text_input_node != undefined || ARI.end_of_day_status != undefined
        || TAXI.is_traveling() || obj_ari.fsm.current_state_id() == PlayerState.Dummy || !obj_ari.is_in_normal_state()) { return; }
    obj_ari.set_idle_simple();
    var _page = new giftchest_page();
    giftchest_rt().book = spawn_baby_journal(_page);
    _page.setup();
}
