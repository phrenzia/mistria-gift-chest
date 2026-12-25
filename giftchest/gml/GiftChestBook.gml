// The window, in the game's own book: people on the left, today's gifts on the right.

function giftchest_item_name(_id) { return local_get(ITEM_PROTOTYPES[_id].name_key); }
function giftchest_npc_name(_id) { return local_get(NPC_PROTOTYPES[_id].name); }
function giftchest_state_text(_s) {
    switch (_s) {
        case "ready": return "Ready to take";
        case "with you": return "With you";
        case "given": return "Gift given today";
        case "away": return "Not in town right now";
    }
    return "Already taken today";
}

function giftchest_page() constructor {
    self.journal = undefined;                                        // filled in by the game's own spawn function
    self.left = undefined;
    self.right = undefined;
    self.detail = undefined;
    self.note = "";

    static close = function() { giftchest_rt().book = undefined; };

    static setup = function() {
        self.left_pilot = self.journal.new_pilot().allow_vertical_wrapping();
        self.right_pilot = self.journal.new_pilot();
        self.journal.left_page.set_sprite(spr_ui_journal_book_page_layout_quests_left);
        self.journal.right_page.set_sprite(spr_ui_journal_book_page_layout_quests_right);
        title_for_journal(ANCHOR.wrap_for_local("Gift chest"), self.journal.left_header, string_to_asset("spr_ui_journal_relationship_gift_icon"));
        self.show(undefined);
    };
    static show = function(_npc) {
        var _p = giftchest_plan(true);
        if (self.left != undefined) { self.left.free(); }
        self.left_pilot.reset();
        self.left = create_scroller(self.journal.left_body).subscribe_to_pilot(self.left_pilot);
        if (_p.ready > 0) { self.button(self.left, self.left_pilot, "Take all " + string(int64(_p.ready)) + " gifts", function(_me) { _me.take(undefined); }, [self]); }
        for (var _i = 0; _i < array_length(_p.people); _i++) {
            var _x = _p.people[_i];
            self.row(giftchest_npc_name(_x.id), (_x.birthday ? "Birthday! " : "") + giftchest_state_text(_x.state), get_small_npc_icon(_x.id),
                _x.state == "given" || _x.state == "away" ? CommonLutIndex.Gray : (_x.birthday ? CommonLutIndex.Red : CommonLutIndex.Standard), _x);
        }
        if (_npc == undefined) { self.overview(_p); } else { self.person(_npc); }
        ANCHOR.set_active_pilot(self.left_pilot);
    };
    static take = function(_npc) {
        var _missed = giftchest_take(_npc);
        self.note = _missed == 0 ? "" : (_missed == 1 ? "1 gift didn't fit." : string(int64(_missed)) + " gifts didn't fit.") + " Free up some slots and try again.";
        self.show(_npc);
        self.note = "";
    };
    static new_right = function(_t) {
        if (self.right != undefined) { self.right.free(); }
        self.right_pilot.reset();
        if (self.detail != undefined) { ANCHOR.free_node(self.detail); }
        self.detail = title_for_journal(ANCHOR.wrap_for_local(_t), self.journal.right_header, spr_ui_journal_quests_details_icon);
        self.right = create_scroller(self.journal.right_body).subscribe_to_pilot(self.right_pilot);
        if (self.note != "") { self.block(self.note, CommonLutIndex.Red); }
    };
    // what to give to whom, one block for each kind of gift
    static overview = function(_p) {
        self.new_right("Today's gifts");
        if (array_length(_p.people) == 0) { self.block("Meet the villagers first. Everyone you've met shows up here.", CommonLutIndex.Standard); return; }
        if (_p.left == 0) { self.block("No more gifts to give right now. New ones are ready tomorrow.", CommonLutIndex.Green); return; }
        var _kinds = [], _who = {};
        for (var _i = 0; _i < array_length(_p.people); _i++) {
            var _x = _p.people[_i], _k = string(_x.item);
            if (_x.state != "ready" && _x.state != "with you") { continue; }
            if (_who[$ _k] == undefined) { _who[$ _k] = ""; array_push(_kinds, _x.item); }
            _who[$ _k] += (_who[$ _k] == "" ? "" : ", ") + giftchest_npc_name(_x.id);
        }
        for (var _i = 0; _i < array_length(_kinds); _i++) { self.block(giftchest_item_name(_kinds[_i]), CommonLutIndex.Blue, _kinds[_i], _who[$ string(_kinds[_i])]); }
        self.block("Hold the gift and give it to them. Everyone takes one gift a day.", CommonLutIndex.Gray);
    };
    static person = function(_npc) {
        var _g = giftchest_gift_for(_npc);
        if (_g == undefined) { self.overview(giftchest_plan()); return; }
        self.new_right(giftchest_npc_name(_npc));
        var _loved = _g.item == ItemId.VoidNewt || _g.item == ItemId.VoidCake || NPC_PROTOTYPES[_npc].loved_gifts.contains(_g.item);
        self.block(giftchest_item_name(_g.item), CommonLutIndex.Blue, _g.item, _loved ? "Loved gift" : "Liked gift");
        self.block(giftchest_state_text(_g.state), _g.state == "ready" || _g.state == "with you" ? CommonLutIndex.Green : CommonLutIndex.Gray);
        if (_npc == NpcId.Holt && giftchest_new_for_holt() != undefined) { self.block("Something new each day, for the achievement of giving one person all their gifts.", CommonLutIndex.Gray); }
        if (_g.state == "ready") { self.button(self.right, self.right_pilot, "Take this gift", function(_me, _id) { _me.take(_id); }, [self, _npc]); }
        self.button(self.right, self.right_pilot, "Show all gifts", function(_me) { _me.overview(giftchest_plan(true)); }, [self]);
    };

    static put = function(_parent, _t, _x, _y, _w, _lut) {
        ANCHOR.text(_parent).set_align(Align.LeftIn, Align.TopIn).set_xy(_x, _y).set_text(ANCHOR.reflow(_t, _w, ANCHOR.get_text_font(), true)).set_lut(COMMON_LUT, _lut);
    };
    static high = function(_t, _w) { return ANCHOR.text_height(_t, _w, undefined, undefined, true); };
    static row = function(_text, _small, _spr, _lut, _x) {
        var _w = self.left.canvas.get_width() - 30, _h = self.high(_text, _w);
        var _el = self.left.new_element(max(24, _h + self.high(_small, _w) + 9)).add_to_pilot(self.left_pilot, true);
        if (_spr != undefined) { ANCHOR.sprite(_el).set_align(Align.LeftIn, Align.Middle).set_x(4).set_sprite(_spr); }
        self.put(_el, _text, 24, 4, _w, _lut);
        self.put(_el, _small, 24, 4 + _h, _w, _x.state == "with you" ? CommonLutIndex.Green : CommonLutIndex.Gray);
        _el.set_tap_callback(function(_me, _id) { _me.person(_id); }, [self, _x.id]);
    };
    // text on the right, with an item picture and a second line when given
    static block = function(_text, _lut, _item = undefined, _small = "") {
        var _x = _item == undefined ? 5 : 26, _w = self.right.canvas.get_width() - _x - 5, _h = self.high(_text, _w);
        var _el = self.right.new_element(max(_item == undefined ? 0 : 26, _h + (_small == "" ? 0 : self.high(_small, _w)) + 9)).add_to_pilot(self.right_pilot, true);
        if (_item != undefined) { ANCHOR.sprite(_el).set_align(Align.LeftIn, Align.TopIn).set_xy(4, 4).set_sprite(ITEM_PROTOTYPES[_item].icon_sprite); }
        self.put(_el, _text, _x, 4, _w, _lut);
        if (_small != "") { self.put(_el, _small, _x, 4 + _h, _w, CommonLutIndex.Standard); }
    };
    static button = function(_scroller, _pilot, _text, _fn, _args) {
        var _el = _scroller.new_element(20).set_sprites_from_key("spr_ui_generic_box_header").add_to_pilot(_pilot, true);
        ANCHOR.text(_el).set_align(Align.Center, Align.Middle).set_text(_text).set_lut(COMMON_LUT, CommonLutIndex.Header);
        _el.set_tap_callback(_fn, _args);
    };
}
