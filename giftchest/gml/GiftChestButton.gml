// The button to the left of the hotbar. It's part of the hotbar, so it comes and goes with it.

// The Extra Bag mod has a button here too. Then this one goes beside it, or on top of it on narrow screens.
function giftchest_button_spot() {
    var _bag = global[$ "__extrabag"], _w = ANCHOR.screen_canvas_size.x, _x = -12, _y = 1;
    if (_bag != undefined && _bag[$ "cfg"] != undefined && _bag.cfg[$ "show_button"] == true) {
        if (_w >= 570) { _x = -44; } else { _y = -31; }
    }
    // the game's key hints grow from the bottom left corner: step above them when they reach this far
    var _g = GLYPH_GUIDE;
    if (_g != undefined && _g.canvas != undefined && _g.canvas.get_enabled() && _g.canvas.get_alpha() > 0) {
        if (4 + _g.backplate.get_width() > floor((_w - 218) / 2) + _x - 28) { _y -= _g.backplate.get_height() + 4; }
    }
    return { x: _x, y: _y };
}
function giftchest_button_step() {
    var _rt = giftchest_rt(), _bar = ANCHOR.get_menu(Menu.Toolbar), _b = _rt.button;
    if (_b != undefined && (_bar == undefined || _b.bar != _bar || _b.node.freed || _b.node.marked_for_death)) { _b = undefined; _rt.button = undefined; }
    if (_bar == undefined || !giftchest_cfg().show_button) { return; }
    if (_b == undefined) {
        var _spr = try_string_to_asset("spr_giftchest_button");
        if (_spr == undefined) { return; }
        var _node = ANCHOR.sprite(_bar.backplate)
            .set_align(Align.LeftOut, Align.Middle)
            .set_xy(-12, 1)
            .set_sprite(_spr)
            .set_speed(0)
            .set_tap_sound(undefined)
            .set_label("giftchest_button")
            .listen_for_hovers()
            .set_think_callback(giftchest_button_think);
        ANCHOR.sprite(_node).set_align(Align.Center, Align.Middle).set_y(-1).set_sprite(string_to_asset("spr_ui_journal_relationship_gift_icon"));
        var _text = ANCHOR.sprite(_node).set_align(Align.RightIn, Align.BottomIn).set_xy(-3, -3).set_sprite(spr_ui_hud_item_count_baked_text).set_speed(0).set_enabled(false);
        _b = { bar: _bar, node: _node, text: _text, left: -1 };
        _rt.button = _b;
    }
    var _s = giftchest_button_spot(), _l = giftchest_plan().left;
    _b.node.set_xy(_s.x, _s.y);
    if (_l != _b.left) { _b.left = _l; _b.text.set_index(_l); _b.text.set_enabled(_l > 0); }
}
// Mouse only, like the hotbar slots: the talk key must keep working while the pointer happens to rest here.
function giftchest_button_think() {
    var _rt = giftchest_rt(), _b = _rt.button;
    if (_b == undefined) { return; }
    var _over = _b.node.is_hovered();
    _b.node.set_index(_over ? 1 : 0);
    if (!_over) { _rt.pressed = false; return; }
    if (INPUT.take_press(InputId.LeftMouse)) { _rt.pressed = true; }
    if (_rt.pressed && mouse_check_button_released(mb_left)) {
        _rt.pressed = false;
        TANGO.play("SoundEffects/UI/UIClick");
        giftchest_open();
    }
}
