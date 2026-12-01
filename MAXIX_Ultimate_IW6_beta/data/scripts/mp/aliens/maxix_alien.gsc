/*
    MAXIX ULTIMATE IW6 - ALIEN / EXTINCTION EDITION (AlterWare PC)
    Version: beta - Dedicated Extinction Host Menu
    Bio-Neon UI + Permanent EN/FR Persistence + Cryptid Aimbot + Kill Aura + Venom-X/Heavy Armory + Co-Op Manager

    Path: data/scripts/mp/aliens/maxix_alien.gsc
    Auto-loaded by AlterWare ONLY when g_gametype == "aliens" (zero conflict with MP!).
    Controls: ADS + MELEE to open | ADS UP | FIRE DOWN | USE SELECT | MELEE BACK
*/

#include common_scripts\utility;
#include maps\mp\_utility;
#include maps\mp\gametypes\_hud_util;

init()
{
    if (getDvar("g_gametype") != "aliens")
        return;

    if (isDefined(level.maxix_alien_loaded))
        return;

    level.maxix_alien_loaded = true;
    level.maxix_alien_version = "beta";

    SetDvar("sv_cheats", 1);
    level thread maxix_a_keep_sv_cheats();
    level thread maxix_a_watch_game_end();
    level thread maxix_a_player_connect_loop();
}

maxix_a_keep_sv_cheats()
{
    level endon("game_ended");
    for (;;)
    {
        if (GetDvarInt("sv_cheats") != 1)
            SetDvar("sv_cheats", 1);
        wait 1.0;
    }
}

maxix_a_watch_game_end()
{
    level waittill("game_ended");

    if (isDefined(level.players))
    {
        for (i = 0; i < level.players.size; i++)
        {
            p = level.players[i];
            if (!isDefined(p)) continue;
            p.maxix_a_open = false;
            p maxix_a_destroy_welcome();
            p maxix_a_destroy_hud();
        }
    }

    if (isDefined(level.maxix_a_anchor))
    {
        level.maxix_a_anchor clearAllTextAfterHudElem();
        level.maxix_a_anchor destroyElem();
        level.maxix_a_anchor = undefined;
    }
    level.maxix_a_strings = [];
    level.maxix_a_flushing = false;
}

maxix_a_player_connect_loop()
{
    level endon("game_ended");

    if (isDefined(level.players))
    {
        for (i = 0; i < level.players.size; i++)
        {
            existing = level.players[i];
            if (isDefined(existing) && (!isDefined(existing.maxix_a_started) || !existing.maxix_a_started))
            {
                existing.maxix_a_started = true;
                existing thread maxix_a_lifecycle();
            }
        }
    }

    for (;;)
    {
        level waittill("connected", player);
        if (isDefined(player) && (!isDefined(player.maxix_a_started) || !player.maxix_a_started))
        {
            player.maxix_a_started = true;
            player thread maxix_a_lifecycle();
        }
    }
}

/* --------------------- PERMANENT PERSISTENCE (STATSGROUP_COMMON) ------- */

maxix_a_theme_to_id(theme_name, is_rainbow)
{
    if (isDefined(is_rainbow) && is_rainbow) return 7;
    if (!isDefined(theme_name)) return 0;
    if (theme_name == "cryptid") return 1;
    if (theme_name == "venom") return 2;
    if (theme_name == "crimson") return 3;
    if (theme_name == "plasma") return 4;
    if (theme_name == "orange") return 5;
    if (theme_name == "ghost") return 6;
    if (theme_name == "rainbow") return 7;
    return 0;
}

maxix_a_id_to_theme(tid)
{
    if (tid == 1) return "cryptid";
    if (tid == 2) return "venom";
    if (tid == 3) return "crimson";
    if (tid == 4) return "plasma";
    if (tid == 5) return "orange";
    if (tid == 6) return "ghost";
    if (tid == 7) return "rainbow";
    return "biogreen";
}

maxix_a_load_persistent_prefs()
{
    low = self getCommonPlayerData("connectionIDChunkLow", 0);
    if (isDefined(low) && low >= 770000000 && low < 780000000)
    {
        rem = low - 770000000;
        lang_id = int(rem / 1000000);
        rem = rem - (lang_id * 1000000);
        mp_tid = int(rem / 10000);
        rem = rem - (mp_tid * 10000);
        al_tid = int(rem / 100);
        cls_id = rem - (al_tid * 100);

        self.maxix_a_saved_mp_tid = mp_tid;
        self.maxix_a_saved_cls_id = cls_id;

        if (lang_id == 1) self.maxix_a_lang = "fr";
        else self.maxix_a_lang = "en";

        if (al_tid == 7)
        {
            self.maxix_a_theme = "biogreen";
            self.maxix_a_rainbow = true;
        }
        else
        {
            self.maxix_a_theme = maxix_a_id_to_theme(al_tid);
            self.maxix_a_rainbow = false;
        }

        SetDvar("maxix_lang", self.maxix_a_lang);
        SetDvar("maxix_alien_theme", self.maxix_a_theme);
        if (self.maxix_a_rainbow) SetDvar("maxix_alien_rainbow", 1);
        else SetDvar("maxix_alien_rainbow", 0);
        return;
    }

    self.maxix_a_saved_mp_tid = 0;
    self.maxix_a_saved_cls_id = 0;
    saved_lang = getDvar("maxix_lang");
    if (isDefined(saved_lang) && saved_lang == "fr") self.maxix_a_lang = "fr";
    else self.maxix_a_lang = "en";

    saved_theme = getDvar("maxix_alien_theme");
    if (isDefined(saved_theme) && saved_theme != "") self.maxix_a_theme = saved_theme;
    else self.maxix_a_theme = "biogreen";
    self.maxix_a_rainbow = (getDvarInt("maxix_alien_rainbow") == 1);
}

maxix_a_save_persistent_prefs()
{
    if (!self isHost()) return;

    mp_tid = 0;
    cls_id = 0;
    low = self getCommonPlayerData("connectionIDChunkLow", 0);
    if (isDefined(low) && low >= 770000000 && low < 780000000)
    {
        rem = low - 770000000;
        old_lang = int(rem / 1000000);
        rem = rem - (old_lang * 1000000);
        mp_tid = int(rem / 10000);
        rem = rem - (mp_tid * 10000);
        old_al = int(rem / 100);
        cls_id = rem - (old_al * 100);
    }
    else
    {
        if (isDefined(self.maxix_a_saved_mp_tid)) mp_tid = self.maxix_a_saved_mp_tid;
        if (isDefined(self.maxix_a_saved_cls_id)) cls_id = self.maxix_a_saved_cls_id;
    }

    lang_id = 0;
    if (isDefined(self.maxix_a_lang) && self.maxix_a_lang == "fr") lang_id = 1;
    al_tid = maxix_a_theme_to_id(self.maxix_a_theme, self.maxix_a_rainbow);

    packed_low = 770000000 + (lang_id * 1000000) + (mp_tid * 10000) + (al_tid * 100) + cls_id;

    self setCommonPlayerData("connectionIDChunkLow", 0, packed_low);
    executecommand("setPlayerDataInt connectionIDChunkLow 0 " + packed_low);
    SetDvar("maxix_lang", self.maxix_a_lang);
    SetDvar("maxix_alien_theme", self.maxix_a_theme);
    executecommand("seta maxix_lang \"" + self.maxix_a_lang + "\"");
    executecommand("seta maxix_alien_theme \"" + self.maxix_a_theme + "\"");
    if (self.maxix_a_rainbow)
    {
        SetDvar("maxix_alien_rainbow", 1);
        executecommand("seta maxix_alien_rainbow \"1\"");
    }
    else
    {
        SetDvar("maxix_alien_rainbow", 0);
        executecommand("seta maxix_alien_rainbow \"0\"");
    }
}

/* --------------------- LIFECYCLE --------------------------------------- */

maxix_a_lifecycle()
{
    self endon("disconnect");
    level endon("game_ended");

    if (!self isHost())
        return;

    self.maxix_a_open = false;
    self.maxix_a_page = "main";
    self.maxix_a_cursor = 0;
    self.maxix_a_hud_ready = false;
    self.maxix_a_input_started = false;
    self.maxix_a_welcome_shown = false;
    self.maxix_a_rainbow_loop = false;

    self maxix_a_load_persistent_prefs();

    // State flags
    self.maxix_a_god = false;
    self.maxix_a_autoheal = false;
    self.maxix_a_autorevive = false;
    self.maxix_a_nofall = false;
    self.maxix_a_invis = false;
    self.maxix_a_notarget = false;
    self.maxix_a_inf_cash = false;
    self.maxix_a_inf_ammo = false;
    self.maxix_a_bottomless = false;
    self.maxix_a_expl_bullets = false;
    self.maxix_a_tp_gun = false;
    self.maxix_a_rocket_gun = false;
    self.maxix_a_vanguard_gun = false;
    self.maxix_a_norecoil = false;
    self.maxix_a_supermelee = false;
    self.maxix_a_god_drill = false;
    self.maxix_a_esp = false;
    self.maxix_a_esp_color = 2; // Bio-Green
    self.maxix_a_aliens_frozen = false;
    self.maxix_a_oneshot = false;
    self.maxix_a_killaura = false;
    self.maxix_a_noclip = false;
    self.maxix_a_ufo = false;
    self.maxix_a_jetpack = false;
    self.maxix_a_multijump = false;
    self.maxix_a_moon = false;
    self.maxix_a_thermal = false;
    self.maxix_a_saved_origin = undefined;
    self.maxix_a_perks = [];
    self.maxix_a_armory_page = 0;
    self.maxix_a_armory_list = [];
    self.maxix_a_armory_map = [];
    self.maxix_a_player_list = [];
    self.maxix_a_selected_player = undefined;

    // Cryptid Aimbot Engine state
    self.maxix_a_aimbot = false;
    self.maxix_a_aim_style = "smooth";
    self.maxix_a_aim_smooth = 0.45;
    self.maxix_a_aim_part = "head";
    self.maxix_a_aim_act = "ads";
    self.maxix_a_aim_fov = 70;
    self.maxix_a_aim_vis = true;

    self.maxix_a_orig_fov = getDvarInt("cg_fov");
    self.maxix_a_orig_third = getDvarInt("camera_thirdPerson");
    self.maxix_a_orig_gun = getDvarInt("cg_drawGun");
    self.maxix_a_orig_gravity = getDvar("g_gravity");
    self.maxix_a_orig_jump = getDvar("jump_height");
    self.maxix_a_orig_fall = getDvar("jump_enableFallDamage");
    self.maxix_a_orig_melee = getDvar("player_meleeRange");
    self.maxix_a_orig_maxhealth = undefined;

    for (;;)
    {
        self waittill("spawned_player");
        wait 0.25;

        maxix_a_init_overflow();

        if (!isDefined(self.maxix_a_orig_maxhealth) && isDefined(self.maxhealth))
            self.maxix_a_orig_maxhealth = self.maxhealth;
        if (!isDefined(level.maxix_a_fx_impact))
            level.maxix_a_fx_impact = loadfx("fx/impacts/large_metalhit_1");

        if (self.maxix_a_invis) self Hide();
        if (self.maxix_a_notarget) self.ignoreme = true;
        if (self.maxix_a_norecoil)
        {
            self Player_RecoilScaleOn(0);
            self SetSpreadOverride(1);
        }

        if (!self.maxix_a_input_started)
        {
            self.maxix_a_input_started = true;
            self thread maxix_a_input_loop();
        }

        if (!self.maxix_a_welcome_shown)
        {
            self.maxix_a_welcome_shown = true;
            self thread maxix_a_show_welcome();
        }
    }
}

/* --------------------- OVERFLOW PROTECTION ENGINE ---------------------- */

maxix_a_init_overflow()
{
    if (isDefined(level.maxix_a_anchor))
        return;

    level.maxix_a_anchor = createServerFontString("default", 1.5);
    level.maxix_a_anchor.archived = false;
    level.maxix_a_anchor.alpha = 0;
    level.maxix_a_anchor setText("maxix_alien_anchor");
    level.maxix_a_anchor clearAllTextAfterHudElem();
    level.maxix_a_strings = [];
    level.maxix_a_flushing = false;
}

maxix_a_release_flush()
{
    level endon("game_ended");
    wait 0.05;
    level.maxix_a_flushing = false;
}

maxix_a_has_string(text)
{
    if (!isDefined(level.maxix_a_strings)) return false;
    for (i = 0; i < level.maxix_a_strings.size; i++)
    {
        if (level.maxix_a_strings[i] == text) return true;
    }
    return false;
}

maxix_a_reg_string(elem, text, force)
{
    if (!isDefined(elem) || !isDefined(text) || text == "") return;
    if (!isDefined(force)) force = false;
    if (!isDefined(level.maxix_a_strings)) level.maxix_a_strings = [];
    if (!force && isDefined(elem.maxix_a_text) && elem.maxix_a_text == text) return;

    if (!maxix_a_has_string(text))
        level.maxix_a_strings[level.maxix_a_strings.size] = text;

    elem.maxix_a_text = text;
    elem setText(text);
}

maxix_a_flush_overflow(skip_elem)
{
    if (!isDefined(level.maxix_a_anchor)) return;
    if (isDefined(level.maxix_a_flushing) && level.maxix_a_flushing) return;

    level.maxix_a_flushing = true;
    level thread maxix_a_release_flush();

    level.maxix_a_anchor clearAllTextAfterHudElem();
    level.maxix_a_strings = [];
    if (isDefined(skip_elem)) skip_elem.maxix_a_text = undefined;

    if (!isDefined(self.maxix_a_hud_ready) || !self.maxix_a_hud_ready) return;

    if (isDefined(self.maxix_a_brand)) self.maxix_a_brand.maxix_a_text = undefined;
    if (isDefined(self.maxix_a_nav_title)) self.maxix_a_nav_title.maxix_a_text = undefined;
    if (isDefined(self.maxix_a_opt_title)) self.maxix_a_opt_title.maxix_a_text = undefined;
    if (isDefined(self.maxix_a_controls)) self.maxix_a_controls.maxix_a_text = undefined;
    if (isDefined(self.maxix_a_nav_text)) self.maxix_a_nav_text.maxix_a_text = undefined;
    if (isDefined(self.maxix_a_opt_text)) self.maxix_a_opt_text.maxix_a_text = undefined;
    if (isDefined(self.maxix_a_status)) self.maxix_a_status.maxix_a_text = undefined;

    if (isDefined(self.maxix_a_brand) && (!isDefined(skip_elem) || self.maxix_a_brand != skip_elem) && isDefined(self.maxix_a_brand_str))
        maxix_a_reg_string(self.maxix_a_brand, self.maxix_a_brand_str, true);
    if (isDefined(self.maxix_a_nav_title) && (!isDefined(skip_elem) || self.maxix_a_nav_title != skip_elem) && isDefined(self.maxix_a_nav_title_str))
        maxix_a_reg_string(self.maxix_a_nav_title, self.maxix_a_nav_title_str, true);
    if (isDefined(self.maxix_a_opt_title) && (!isDefined(skip_elem) || self.maxix_a_opt_title != skip_elem) && isDefined(self.maxix_a_opt_title_str))
        maxix_a_reg_string(self.maxix_a_opt_title, self.maxix_a_opt_title_str, true);
    if (isDefined(self.maxix_a_controls) && (!isDefined(skip_elem) || self.maxix_a_controls != skip_elem) && isDefined(self.maxix_a_controls_str))
        maxix_a_reg_string(self.maxix_a_controls, self.maxix_a_controls_str, true);
    if (isDefined(self.maxix_a_nav_text) && (!isDefined(skip_elem) || self.maxix_a_nav_text != skip_elem) && isDefined(self.maxix_a_last_nav))
        maxix_a_reg_string(self.maxix_a_nav_text, self.maxix_a_last_nav, true);
    if (isDefined(self.maxix_a_opt_text) && (!isDefined(skip_elem) || self.maxix_a_opt_text != skip_elem) && isDefined(self.maxix_a_last_opt))
        maxix_a_reg_string(self.maxix_a_opt_text, self.maxix_a_last_opt, true);
    if (isDefined(self.maxix_a_status) && (!isDefined(skip_elem) || self.maxix_a_status != skip_elem) && isDefined(self.maxix_a_last_status))
        maxix_a_reg_string(self.maxix_a_status, self.maxix_a_last_status, true);
}

maxix_a_safe_text(elem, text)
{
    if (!isDefined(elem) || !isDefined(text) || text == "") return;
    if (!isDefined(level.maxix_a_anchor)) maxix_a_init_overflow();

    flushed = false;
    if (!maxix_a_has_string(text) && level.maxix_a_strings.size >= 45)
    {
        self maxix_a_flush_overflow(elem);
        flushed = true;
    }
    maxix_a_reg_string(elem, text, flushed);
}

maxix_a_clip_label(s, max_len)
{
    if (!isDefined(s)) return "";
    if (s.size <= max_len) return s;
    return GetSubStr(s, 0, max_len - 2) + "..";
}

/* --------------------- ALIEN WELCOME BANNER ---------------------------- */

maxix_a_cleanup_welcome()
{
    if (isDefined(self.maxix_a_welcome_elems))
    {
        for (i = 0; i < self.maxix_a_welcome_elems.size; i++)
        {
            if (isDefined(self.maxix_a_welcome_elems[i]))
                self.maxix_a_welcome_elems[i] destroyElem();
        }
    }
    self.maxix_a_welcome_elems = [];
}

maxix_a_destroy_welcome()
{
    self notify("maxix_a_kill_welcome");
    self maxix_a_cleanup_welcome();
}

maxix_a_show_welcome()
{
    self endon("disconnect");
    level endon("game_ended");

    self maxix_a_destroy_welcome();
    self endon("maxix_a_kill_welcome");

    wait 0.70;
    if (self.maxix_a_open) return;

    if (self.maxix_a_lang == "fr")
        self iPrintLn("^2[MAXIX ALIEN]^7 Bienvenue ^5" + self.name + "^7 ! ^2VISER + MELEE^7 pour ouvrir.");
    else
        self iPrintLn("^2[MAXIX ALIEN]^7 Welcome ^5" + self.name + "^7 ! Press ^2ADS + MELEE^7 to open.");

    self.maxix_a_welcome_elems = [];
    bg = self createIcon("white", 340, 58);
    bg setPoint("TOP", "TOP", 0, 26);
    bg.color = (0.010, 0.032, 0.024);
    bg.alpha = 0;
    bg.sort = 20;
    bg.archived = false;
    bg.hideWhenInMenu = true;
    self.maxix_a_welcome_elems[0] = bg;

    bar_t = self createIcon("white", 340, 2);
    bar_t setPoint("TOP", "TOP", 0, 26);
    bar_t.color = (0.12, 0.96, 0.36);
    bar_t.alpha = 0;
    bar_t.sort = 21;
    bar_t.archived = false;
    bar_t.hideWhenInMenu = true;
    self.maxix_a_welcome_elems[1] = bar_t;

    bar_b = self createIcon("white", 340, 1);
    bar_b setPoint("TOP", "TOP", 0, 83);
    bar_b.color = (0.06, 0.88, 0.78);
    bar_b.alpha = 0;
    bar_b.sort = 21;
    bar_b.archived = false;
    bar_b.hideWhenInMenu = true;
    self.maxix_a_welcome_elems[2] = bar_b;

    txt = self createFontString("default", 1.05);
    txt setPoint("TOP", "TOP", 0, 34);
    txt.color = (0.94, 1.0, 0.96);
    txt.alpha = 0;
    txt.sort = 22;
    txt.archived = false;
    txt.hideWhenInMenu = true;
    if (self.maxix_a_lang == "fr")
        w_str = "^2M^7 MAXIX ALIEN ^2//^7 EXTINCTION [beta]\nMenu Hote Extinction Actif\n^2VISER + MELEE^7 pour ouvrir le menu";
    else
        w_str = "^2M^7 MAXIX ALIEN ^2//^7 EXTINCTION [beta]\nExtinction Host Menu Active\n^2ADS + MELEE^7 to open menu";
    self maxix_a_safe_text(txt, w_str);
    self.maxix_a_welcome_elems[3] = txt;

    bg moveOverTime(0.30); bg.y = 46; bg fadeOverTime(0.30); bg.alpha = 0.90;
    bar_t moveOverTime(0.30); bar_t.y = 46; bar_t fadeOverTime(0.30); bar_t.alpha = 1.0;
    bar_b moveOverTime(0.30); bar_b.y = 103; bar_b fadeOverTime(0.30); bar_b.alpha = 0.75;
    txt moveOverTime(0.30); txt.y = 54; txt fadeOverTime(0.30); txt.alpha = 1.0;

    wait 4.50;

    bg fadeOverTime(0.45); bg.alpha = 0;
    bar_t fadeOverTime(0.45); bar_t.alpha = 0;
    bar_b fadeOverTime(0.45); bar_b.alpha = 0;
    txt fadeOverTime(0.45); txt.alpha = 0;

    wait 0.50;
    self maxix_a_cleanup_welcome();
}

/* --------------------- ALIEN BIO-NEON HUD LAYOUT ----------------------- */

maxix_a_add_rect(shader, w, h, x, y, color, alpha, sort_order)
{
    el = self createIcon(shader, w, h);
    el.color = color;
    el.maxix_alpha = alpha;
    el.alpha = 0;
    el.sort = sort_order;
    el.archived = false;
    el.hideWhenInMenu = true;
    el setPoint("TOP_LEFT", "TOPCENTER", x, y);
    self.maxix_a_hud[self.maxix_a_hud.size] = el;
    return el;
}

maxix_a_add_text(text, scale, x, y, color, sort_order)
{
    el = self createFontString("default", scale);
    el setPoint("TOP_LEFT", "TOPCENTER", x, y);
    el.color = color;
    el.maxix_alpha = 1;
    el.alpha = 0;
    el.sort = sort_order;
    el.archived = false;
    el.hideWhenInMenu = true;
    if (text != "") self maxix_a_safe_text(el, text);
    self.maxix_a_hud[self.maxix_a_hud.size] = el;
    return el;
}

maxix_a_create_hud()
{
    self maxix_a_destroy_hud();
    self.maxix_a_hud = [];

    self.maxix_a_line_h = 12;
    x0 = -395;
    y0 = 126;
    panel_w = 396;
    header_h = 30;
    body_h = 204;
    footer_h = 38;
    sidebar_w = 128;

    body_y = y0 + header_h;
    self.maxix_a_list_y = body_y + 22;
    footer_y = body_y + body_h;
    divider_x = x0 + sidebar_w;

    self.maxix_a_nav_x = x0 + 5;
    self.maxix_a_nav_w = sidebar_w - 10;
    self.maxix_a_opt_x = divider_x + 6;
    self.maxix_a_opt_w = (panel_w - sidebar_w) - 12;
    self.maxix_a_hl_w = self.maxix_a_nav_w;

    self.maxix_a_brand_str = "^2M^7 MAXIX  ^2//^7  ALIEN EXTINCTION   ^2" + level.maxix_alien_version;
    if (self.maxix_a_lang == "fr")
    {
        self.maxix_a_nav_title_str = "^2SECTEURS";
        self.maxix_a_opt_title_str = "^2SYSTEMES ALIEN";
        self.maxix_a_controls_str = "^2VISER^7 HAUT  ^2|^7  ^2TIR^7 BAS  ^2|^7  ^2UTILISER^7 OK  ^2|^7  ^2MELEE^7 RETOUR";
    }
    else
    {
        self.maxix_a_nav_title_str = "^2SECTORS";
        self.maxix_a_opt_title_str = "^2ALIEN SYSTEMS";
        self.maxix_a_controls_str = "^2ADS^7 UP  ^2|^7  ^2FIRE^7 DOWN  ^2|^7  ^2USE^7 OK  ^2|^7  ^2MELEE^7 BACK";
    }

    // 6 rectangles (Bio-Obsidian + Neon Bio-Green accents)
    self.maxix_a_panel = self maxix_a_add_rect("white", panel_w, header_h + body_h + footer_h, x0, y0, (0.010, 0.028, 0.022), 0.90, 1);
    self.maxix_a_header = self maxix_a_add_rect("white", panel_w, header_h - 2, x0, y0 + 2, (0.018, 0.055, 0.040), 0.96, 2);
    self.maxix_a_topline = self maxix_a_add_rect("white", panel_w, 2, x0, y0, (0.12, 0.96, 0.36), 1.0, 6);
    self.maxix_a_divider = self maxix_a_add_rect("white", 1, body_h, divider_x, body_y, (0.12, 0.96, 0.36), 0.80, 5);
    self.maxix_a_footline = self maxix_a_add_rect("white", panel_w, 1, x0, footer_y, (0.06, 0.88, 0.78), 0.65, 5);
    self.maxix_a_hl = self maxix_a_add_rect("white", self.maxix_a_nav_w, self.maxix_a_line_h, self.maxix_a_nav_x, self.maxix_a_list_y, (0.12, 0.96, 0.36), 0.34, 4);

    // 7 text elements (Total = 13 HUD elements)
    self.maxix_a_brand = self maxix_a_add_text(self.maxix_a_brand_str, 0.94, x0 + 10, y0 + 8, (0.94, 1.0, 0.96), 9);
    self.maxix_a_nav_title = self maxix_a_add_text(self.maxix_a_nav_title_str, 0.72, x0 + 10, body_y + 6, (0.16, 0.98, 0.42), 9);
    self.maxix_a_opt_title = self maxix_a_add_text(self.maxix_a_opt_title_str, 0.72, divider_x + 12, body_y + 6, (0.16, 0.98, 0.42), 9);
    self.maxix_a_nav_text = self maxix_a_add_text("", 1.0, x0 + 10, self.maxix_a_list_y, (0.92, 0.98, 0.95), 9);
    self.maxix_a_opt_text = self maxix_a_add_text("", 1.0, divider_x + 12, self.maxix_a_list_y, (0.92, 0.98, 0.95), 9);
    self.maxix_a_status = self maxix_a_add_text("", 0.74, x0 + 10, footer_y + 5, (0.55, 0.96, 0.82), 9);
    self.maxix_a_controls = self maxix_a_add_text(self.maxix_a_controls_str, 0.70, x0 + 10, footer_y + 20, (0.80, 0.92, 0.88), 9);

    self.maxix_a_last_nav = undefined;
    self.maxix_a_last_opt = undefined;
    self.maxix_a_last_status = undefined;
    self.maxix_a_hud_ready = true;

    was_rb = self.maxix_a_rainbow;
    self maxix_a_apply_theme(self.maxix_a_theme, true);
    if (was_rb) self maxix_a_toggle_rainbow(true, true);
}

maxix_a_destroy_hud()
{
    if (isDefined(self.maxix_a_hud))
    {
        for (i = 0; i < self.maxix_a_hud.size; i++)
        {
            if (isDefined(self.maxix_a_hud[i]))
                self.maxix_a_hud[i] destroyElem();
        }
    }
    self.maxix_a_hud = [];
    self.maxix_a_panel = undefined;
    self.maxix_a_brand = undefined;
    self.maxix_a_nav_title = undefined;
    self.maxix_a_opt_title = undefined;
    self.maxix_a_nav_text = undefined;
    self.maxix_a_opt_text = undefined;
    self.maxix_a_status = undefined;
    self.maxix_a_controls = undefined;
    self.maxix_a_hl = undefined;
    self.maxix_a_hud_ready = false;
}

maxix_a_hud_intact()
{
    if (!isDefined(self.maxix_a_hud_ready) || !self.maxix_a_hud_ready) return false;
    if (!isDefined(self.maxix_a_panel) || !isDefined(self.maxix_a_brand)) return false;
    if (!isDefined(self.maxix_a_nav_text) || !isDefined(self.maxix_a_opt_text)) return false;
    if (!isDefined(self.maxix_a_status) || !isDefined(self.maxix_a_controls)) return false;
    return true;
}

maxix_a_set_visible(visible)
{
    if (!isDefined(self.maxix_a_hud)) return;
    for (i = 0; i < self.maxix_a_hud.size; i++)
    {
        el = self.maxix_a_hud[i];
        if (!isDefined(el)) continue;
        if (visible)
        {
            a = 1;
            if (isDefined(el.maxix_alpha)) a = el.maxix_alpha;
            el fadeOverTime(0.12);
            el.alpha = a;
        }
        else
        {
            el fadeOverTime(0.10);
            el.alpha = 0;
        }
    }
}

maxix_a_pos_hl(tx, tw, ty, animate)
{
    if (!isDefined(self.maxix_a_hl)) return;
    if (!isDefined(self.maxix_a_hl_w) || self.maxix_a_hl_w != tw)
    {
        self.maxix_a_hl setShader("white", tw, self.maxix_a_line_h);
        self.maxix_a_hl_w = tw;
        self.maxix_a_hl.x = tx;
        self.maxix_a_hl.y = ty;
        return;
    }
    self.maxix_a_hl.x = tx;
    if (isDefined(animate) && animate) self.maxix_a_hl moveOverTime(0.06);
    self.maxix_a_hl.y = ty;
}

/* --------------------- MENU STRUCTURE (13 SECTORS, <= 200 CHARS/PAGE) -- */

maxix_a_get_categories()
{
    return ["SELF", "AIMBOT", "ECONOMY", "WEAPONS", "DRILL", "CRYPTIDS", "MOVEMENT", "PERKS", "PLAYERS", "VISUALS", "EXTINCTION", "THEMES", "LANGUAGE"];
}

maxix_a_get_items(page_name)
{
    switch (page_name)
    {
        case "main": return self maxix_a_get_categories();
        case "self_main": return ["SUPER SOLDIER (ALL)", "God Mode", "Auto Heal", "Auto Self-Revive", "No Fall Damage", "Invisibility", "No Target (Aliens)", "+5 Self-Revives", "Revive ALL Downed", "Heal / Boost 300 HP", "Restore Self", "BACK"];
        case "aimbot": return ["Toggle Aimbot", "Style: Legit", "Style: Smooth", "Style: Snap", "Style: Rage Auto", "Style: Silent Kill", "AIMBOT SETTINGS >", "Aim Assist Toggle", "Disable Aimbot", "BACK"];
        case "aimbot_cfg": return ["Aim Part (Head/Body)", "Activation (ADS/All)", "Cycle FOV (35-180)", "Wall Visibility", "Aim Assist Toggle", "Disable Aimbot", "BACK"];
        case "economy": return ["Give $1,000 Cash", "Give $5,000 Cash", "Max Cash ($60,000)", "Infinite Cash Loop", "+1 Skill Point", "+5 Skill Points", "Max Skill Pts (50)", "Max 6 Upgrades Lvl4", "+50 Teeth (Tokens)", "5000 Teeth & Armory", "BACK"];
        case "weapons": return ["Infinite Ammo", "Bottomless Clip", "Explosive Bullets", "Teleport Gun", "No Recoil & Spread", "Super Melee Range", "Refill All Ammo", "ALIEN ARMORY >", "HEAVY & VENOM-X >", "Drop Current Weapon", "Disable Weapon Mods", "BACK"];
        case "heavy_weapons": return ["Rocket Gun (MAAWS)", "Vanguard Missile Gun", "Minigun (Lvl 4)", "MK32 Launcher (Lvl4)", "MAAWS Launcher", "Panzerfaust 3", "Venom-X (Base)", "Venom-X (Fire)", "Venom-X (Lightning)", "Venom-X (Stun)", "BACK"];
        case "alien_armory": return self maxix_a_build_armory_items();
        case "drill_hive": return ["Invincible Drill", "Repair Drill 100%", "Teleport To Drill", "Print Drill Health", "Print Hive Progress", "Disable Drill Mods", "BACK"];
        case "cryptids": return ["Oracle Alien ESP", "Cycle ESP Color", "Kill Aura (220u)", "Kill All Aliens", "Freeze Aliens", "TP Aliens In Front", "Pull Aliens To Aim", "One-Shot Aliens", "Count Active Aliens", "Disable Cryptid Mods", "BACK"];
        case "movement": return ["Toggle Noclip", "Toggle UFO Fly", "Exo Jetpack", "Multi-Jump", "Moon Gravity", "Super Jump 120", "Speed x1.5", "Speed x2.0", "Save Position", "Return Position", "Restore Movement", "BACK"];
        case "perks": return ["Give All 14 Perks", "Fast Reload", "Quickdraw", "Lightweight", "Marathon", "Stalker", "Fast Regen", "Bullet Accuracy", "Clear MAXIX Perks", "BACK"];
        case "players": return ["SELECT PLAYER >", "Heal ALL Players", "Revive ALL Downed", "Give $5,000 To ALL", "+5 Skill Pts To ALL", "Max Upgrades ALL", "God Mode ALL", "Teleport ALL To Me", "List Players", "BACK"];
        case "player_select": return self maxix_a_build_player_list();
        case "player_actions": return ["Heal / Revive Target", "Give $10,000 Cash", "+10 Skill Points", "Max 6 Upgrades", "Give God Mode", "+5 Self-Revives", "Teleport To Target", "Summon Target To Me", "BACK"];
        case "visuals": return ["Third Person", "Weapon Model", "FOV 90", "FOV 100", "FOV 110 (ProMod)", "FOV 120 (Max)", "Fullbright Toggle", "Laser Sight Toggle", "Thermal Vision", "Restore Visuals", "BACK"];
        case "extinction": return ["Unlock All Alien", "Prestige 25 (MAX)", "Rank 31 (MAX)", "+100,000 Score", "Slow Motion 0.50x", "Normal Speed 1.0x", "Turbo Speed 1.5x", "Fast Restart", "Full Map Restart", "Refresh Menu HUD", "Restore All", "BACK"];
        case "themes": return ["Bio-Green (Default)", "Cryptid Purple", "Venom Cyan", "Hive Crimson", "Plasma Gold", "Bio-Orange", "Ghost White", "Rainbow Bio-Pulse", "BACK"];
        case "language": return ["English (Default)", "Francais (French)", "BACK"];
    }
    return ["BACK"];
}

maxix_a_get_active_cat()
{
    if (self.maxix_a_page == "main") return self.maxix_a_cursor;
    if (self.maxix_a_page == "self_main") return 0;
    if (self.maxix_a_page == "aimbot" || self.maxix_a_page == "aimbot_cfg") return 1;
    if (self.maxix_a_page == "economy") return 2;
    if (self.maxix_a_page == "weapons" || self.maxix_a_page == "alien_armory" || self.maxix_a_page == "heavy_weapons") return 3;
    if (self.maxix_a_page == "drill_hive") return 4;
    if (self.maxix_a_page == "cryptids") return 5;
    if (self.maxix_a_page == "movement") return 6;
    if (self.maxix_a_page == "perks") return 7;
    if (self.maxix_a_page == "players" || self.maxix_a_page == "player_select" || self.maxix_a_page == "player_actions") return 8;
    if (self.maxix_a_page == "visuals") return 9;
    if (self.maxix_a_page == "extinction") return 10;
    if (self.maxix_a_page == "themes") return 11;
    if (self.maxix_a_page == "language") return 12;
    return 0;
}

maxix_a_preview_page()
{
    switch (self.maxix_a_cursor)
    {
        case 0: return "self_main";
        case 1: return "aimbot";
        case 2: return "economy";
        case 3: return "weapons";
        case 4: return "drill_hive";
        case 5: return "cryptids";
        case 6: return "movement";
        case 7: return "perks";
        case 8: return "players";
        case 9: return "visuals";
        case 10: return "extinction";
        case 11: return "themes";
        case 12: return "language";
    }
    return "self_main";
}

maxix_a_status_color(st)
{
    if (st == "STATUS: ON" || st == "STATUS: ACTIVE" || st == "STATUS: CUSTOM")
        return (0.20, 0.98, 0.45);
    if (st == "STATUS: OFF" || st == "STATUS: INACTIVE")
        return (1.0, 0.40, 0.36);
    return (0.55, 0.96, 0.85);
}

maxix_a_get_status()
{
    p = self.maxix_a_page;
    idx = self.maxix_a_cursor;
    if (p == "main") return "STATUS: READY";
    if (p == "self_main")
    {
        if (idx == 1) { if (self.maxix_a_god) return "STATUS: ON"; return "STATUS: OFF"; }
        if (idx == 2) { if (self.maxix_a_autoheal) return "STATUS: ON"; return "STATUS: OFF"; }
        if (idx == 3) { if (self.maxix_a_autorevive) return "STATUS: ON"; return "STATUS: OFF"; }
        if (idx == 4) { if (getDvarInt("jump_enableFallDamage") == 0) return "STATUS: ON"; return "STATUS: OFF"; }
        if (idx == 5) { if (self.maxix_a_invis) return "STATUS: ON"; return "STATUS: OFF"; }
        if (idx == 6) { if (self.maxix_a_notarget) return "STATUS: ON"; return "STATUS: OFF"; }
    }
    if (p == "aimbot")
    {
        if (idx == 0) { if (self.maxix_a_aimbot) return "STATUS: ON"; return "STATUS: OFF"; }
        if (idx == 1) { if (self.maxix_a_aim_style == "legit") return "STATUS: ACTIVE"; return "STATUS: READY"; }
        if (idx == 2) { if (self.maxix_a_aim_style == "smooth") return "STATUS: ACTIVE"; return "STATUS: READY"; }
        if (idx == 3) { if (self.maxix_a_aim_style == "snap") return "STATUS: ACTIVE"; return "STATUS: READY"; }
        if (idx == 4) { if (self.maxix_a_aim_style == "rage") return "STATUS: ACTIVE"; return "STATUS: READY"; }
        if (idx == 5) { if (self.maxix_a_aim_style == "unfair") return "STATUS: ACTIVE"; return "STATUS: READY"; }
        if (idx == 7) { if (getDvarInt("aimassist_enabled")) return "STATUS: ON"; return "STATUS: OFF"; }
    }
    if (p == "aimbot_cfg")
    {
        if (idx == 0 || idx == 1 || idx == 2) return "STATUS: CUSTOM";
        if (idx == 3) { if (self.maxix_a_aim_vis) return "STATUS: ON"; return "STATUS: OFF"; }
        if (idx == 4) { if (getDvarInt("aimassist_enabled")) return "STATUS: ON"; return "STATUS: OFF"; }
    }
    if (p == "economy" && idx == 3) { if (self.maxix_a_inf_cash) return "STATUS: ON"; return "STATUS: OFF"; }
    if (p == "weapons")
    {
        if (idx == 0) { if (self.maxix_a_inf_ammo) return "STATUS: ON"; return "STATUS: OFF"; }
        if (idx == 1) { if (self.maxix_a_bottomless) return "STATUS: ON"; return "STATUS: OFF"; }
        if (idx == 2) { if (self.maxix_a_expl_bullets) return "STATUS: ON"; return "STATUS: OFF"; }
        if (idx == 3) { if (self.maxix_a_tp_gun) return "STATUS: ON"; return "STATUS: OFF"; }
        if (idx == 4) { if (self.maxix_a_norecoil) return "STATUS: ON"; return "STATUS: OFF"; }
        if (idx == 5) { if (self.maxix_a_supermelee) return "STATUS: ON"; return "STATUS: OFF"; }
    }
    if (p == "drill_hive" && idx == 0) { if (self.maxix_a_god_drill) return "STATUS: ON"; return "STATUS: OFF"; }
    if (p == "heavy_weapons")
    {
        if (idx == 0) { if (self.maxix_a_rocket_gun) return "STATUS: ON"; return "STATUS: OFF"; }
        if (idx == 1) { if (self.maxix_a_vanguard_gun) return "STATUS: ON"; return "STATUS: OFF"; }
    }
    if (p == "cryptids")
    {
        if (idx == 0) { if (self.maxix_a_esp) return "STATUS: ON"; return "STATUS: OFF"; }
        if (idx == 1) return "STATUS: CUSTOM";
        if (idx == 2) { if (self.maxix_a_killaura) return "STATUS: ON"; return "STATUS: OFF"; }
        if (idx == 4) { if (self.maxix_a_aliens_frozen) return "STATUS: ON"; return "STATUS: OFF"; }
        if (idx == 7) { if (self.maxix_a_oneshot) return "STATUS: ON"; return "STATUS: OFF"; }
    }
    if (p == "movement")
    {
        if (idx == 0) { if (self.maxix_a_noclip) return "STATUS: ON"; return "STATUS: OFF"; }
        if (idx == 1) { if (self.maxix_a_ufo) return "STATUS: ON"; return "STATUS: OFF"; }
        if (idx == 2) { if (self.maxix_a_jetpack) return "STATUS: ON"; return "STATUS: OFF"; }
        if (idx == 3) { if (self.maxix_a_multijump) return "STATUS: ON"; return "STATUS: OFF"; }
        if (idx == 4) { if (self.maxix_a_moon) return "STATUS: ON"; return "STATUS: OFF"; }
    }
    if (p == "visuals")
    {
        if (idx == 0) { if (getDvarInt("camera_thirdPerson")) return "STATUS: ON"; return "STATUS: OFF"; }
        if (idx == 1) { if (getDvarInt("cg_drawGun")) return "STATUS: ON"; return "STATUS: OFF"; }
        if (idx == 6) { if (getDvarInt("r_fullbright")) return "STATUS: ON"; return "STATUS: OFF"; }
        if (idx == 7) { if (getDvarInt("cg_laserForceOn")) return "STATUS: ON"; return "STATUS: OFF"; }
        if (idx == 8) { if (self.maxix_a_thermal) return "STATUS: ON"; return "STATUS: OFF"; }
    }
    if (p == "themes")
    {
        if (idx == 7) { if (self.maxix_a_rainbow) return "STATUS: ON"; return "STATUS: OFF"; }
        return "STATUS: CUSTOM";
    }
    if (p == "language")
    {
        if (idx == 0) { if (self.maxix_a_lang != "fr") return "STATUS: ACTIVE"; return "STATUS: READY"; }
        if (idx == 1) { if (self.maxix_a_lang == "fr") return "STATUS: ACTIVE"; return "STATUS: READY"; }
    }
    return "STATUS: READY";
}

maxix_a_draw_menu(animate)
{
    if (!self maxix_a_hud_intact()) return;
    if (!isDefined(animate)) animate = true;

    cats = self maxix_a_get_categories();
    active_cat = self maxix_a_get_active_cat();

    if (self.maxix_a_page == "main")
    {
        if (self.maxix_a_cursor < 0) self.maxix_a_cursor = cats.size - 1;
        if (self.maxix_a_cursor >= cats.size) self.maxix_a_cursor = 0;
        active_cat = self.maxix_a_cursor;
        disp = self maxix_a_get_items(self maxix_a_preview_page());
    }
    else
    {
        disp = self maxix_a_get_items(self.maxix_a_page);
        if (self.maxix_a_cursor < 0) self.maxix_a_cursor = disp.size - 1;
        if (self.maxix_a_cursor >= disp.size) self.maxix_a_cursor = 0;
    }

    nav_out = "";
    for (i = 0; i < cats.size; i++)
    {
        nav_out += maxix_a_clip_label(self maxix_a_tr(cats[i]), 13);
        if (i < cats.size - 1) nav_out += "\n";
    }
    if (!isDefined(self.maxix_a_last_nav) || self.maxix_a_last_nav != nav_out)
    {
        self.maxix_a_last_nav = nav_out;
        self maxix_a_safe_text(self.maxix_a_nav_text, nav_out);
    }

    opt_out = "";
    for (j = 0; j < disp.size; j++)
    {
        opt_out += maxix_a_clip_label(self maxix_a_tr(disp[j]), 24);
        if (j < disp.size - 1) opt_out += "\n";
    }
    if (!isDefined(self.maxix_a_last_opt) || self.maxix_a_last_opt != opt_out)
    {
        self.maxix_a_last_opt = opt_out;
        self maxix_a_safe_text(self.maxix_a_opt_text, opt_out);
    }

    if (self.maxix_a_page == "main")
    {
        self maxix_a_pos_hl(self.maxix_a_nav_x, self.maxix_a_nav_w, self.maxix_a_list_y + (active_cat * self.maxix_a_line_h), animate);
        self.maxix_a_nav_text.color = (0.94, 1.0, 0.96);
        self.maxix_a_opt_text.color = (0.55, 0.72, 0.65);
    }
    else
    {
        self maxix_a_pos_hl(self.maxix_a_opt_x, self.maxix_a_opt_w, self.maxix_a_list_y + (self.maxix_a_cursor * self.maxix_a_line_h), animate);
        self.maxix_a_nav_text.color = (0.55, 0.70, 0.64);
        self.maxix_a_opt_text.color = (0.94, 1.0, 0.96);
    }

    st = self maxix_a_get_status();
    disp_st = self maxix_a_tr(st);
    if (!isDefined(self.maxix_a_last_status) || self.maxix_a_last_status != disp_st)
    {
        self.maxix_a_last_status = disp_st;
        self maxix_a_safe_text(self.maxix_a_status, disp_st);
    }
    self.maxix_a_status.color = self maxix_a_status_color(st);
}

/* --------------------- CONTROLLER INPUT LOOP --------------------------- */

maxix_a_open_menu()
{
    self maxix_a_destroy_welcome();
    if (!self maxix_a_hud_intact()) self maxix_a_create_hud();
    self.maxix_a_open = true;
    self.maxix_a_page = "main";
    self.maxix_a_cursor = 0;
    self maxix_a_set_visible(true);
    self maxix_a_draw_menu(false);
}

maxix_a_close_menu()
{
    self.maxix_a_open = false;
    self maxix_a_set_visible(false);
    if (isDefined(level.maxix_a_strings) && level.maxix_a_strings.size >= 45)
        self maxix_a_flush_overflow(undefined);
}

maxix_a_go_back()
{
    if (self.maxix_a_page == "main")
    {
        self maxix_a_close_menu();
        return;
    }
    if (self.maxix_a_page == "aimbot_cfg")
    {
        self.maxix_a_page = "aimbot";
        self.maxix_a_cursor = 6;
        self maxix_a_draw_menu(false);
        return;
    }
    if (self.maxix_a_page == "alien_armory")
    {
        self.maxix_a_page = "weapons";
        self.maxix_a_cursor = 7;
        self maxix_a_draw_menu(false);
        return;
    }
    if (self.maxix_a_page == "heavy_weapons")
    {
        self.maxix_a_page = "weapons";
        self.maxix_a_cursor = 8;
        self maxix_a_draw_menu(false);
        return;
    }
    if (self.maxix_a_page == "player_actions")
    {
        self.maxix_a_page = "player_select";
        self.maxix_a_cursor = 0;
        self maxix_a_draw_menu(false);
        return;
    }
    if (self.maxix_a_page == "player_select")
    {
        self.maxix_a_page = "players";
        self.maxix_a_cursor = 0;
        self maxix_a_draw_menu(false);
        return;
    }
    cat = self maxix_a_get_active_cat();
    self.maxix_a_page = "main";
    self.maxix_a_cursor = cat;
    self maxix_a_draw_menu(false);
}

maxix_a_input_loop()
{
    self endon("disconnect");
    level endon("game_ended");

    for (;;)
    {
        if (!self isHost() || !isAlive(self))
        {
            if (self.maxix_a_open) self maxix_a_close_menu();
        }
        else if (!self.maxix_a_open)
        {
            if (self adsButtonPressed() && self meleeButtonPressed())
            {
                self maxix_a_open_menu();
                while (self adsButtonPressed() && self meleeButtonPressed()) wait 0.05;
            }
        }
        else
        {
            if (self meleeButtonPressed() && !self adsButtonPressed())
            {
                self maxix_a_go_back();
                while (self meleeButtonPressed()) wait 0.05;
            }
            else if (self attackButtonPressed() && !self adsButtonPressed())
            {
                self.maxix_a_cursor++;
                self maxix_a_draw_menu(true);
                while (self attackButtonPressed()) wait 0.05;
            }
            else if (self adsButtonPressed() && !self attackButtonPressed())
            {
                self.maxix_a_cursor--;
                self maxix_a_draw_menu(true);
                while (self adsButtonPressed()) wait 0.05;
            }
            else if (self useButtonPressed())
            {
                self maxix_a_select();
                while (self useButtonPressed()) wait 0.05;
            }
        }
        wait 0.05;
    }
}

/* --------------------- MENU ACTION ROUTER ------------------------------ */

maxix_a_select()
{
    p = self.maxix_a_page;
    idx = self.maxix_a_cursor;

    if (p == "main")
    {
        self.maxix_a_page = self maxix_a_preview_page();
        self.maxix_a_cursor = 0;
        self maxix_a_draw_menu(false);
        return;
    }

    if (p == "self_main")
    {
        switch (idx)
        {
            case 0: self maxix_a_super_soldier(); break;
            case 1: self maxix_a_toggle_god(); break;
            case 2: self maxix_a_toggle_autoheal(); break;
            case 3: self maxix_a_toggle_autorevive(); break;
            case 4: self maxix_a_toggle_nofall(); break;
            case 5: self maxix_a_toggle_invis(); break;
            case 6: self maxix_a_toggle_notarget(); break;
            case 7: self maxix_a_give_self_revives(self, 5); break;
            case 8: self maxix_a_revive_all_players(); break;
            case 9: self.maxhealth = 300; self.health = 300; self iPrintLn("^2[MAXIX ALIEN]^7 Health boosted to 300 HP."); break;
            case 10: self maxix_a_restore_self(); break;
            default: self maxix_a_go_back(); return;
        }
        self maxix_a_draw_menu(false);
        return;
    }

    if (p == "aimbot")
    {
        switch (idx)
        {
            case 0: self maxix_a_toggle_aimbot(); break;
            case 1: self maxix_a_set_aim_style("legit", 0.28); break;
            case 2: self maxix_a_set_aim_style("smooth", 0.45); break;
            case 3: self maxix_a_set_aim_style("snap", 1.0); break;
            case 4: self maxix_a_set_aim_style("rage", 1.0); break;
            case 5: self maxix_a_set_aim_style("unfair", 1.0); break;
            case 6: self.maxix_a_page = "aimbot_cfg"; self.maxix_a_cursor = 0; break;
            case 7:
                cur = getDvarInt("aimassist_enabled");
                SetDvar("aimassist_enabled", !cur);
                if (!cur) self iPrintLn("^2[MAXIX AIMBOT]^7 Aim Assist ON.");
                else self iPrintLn("^2[MAXIX AIMBOT]^7 Aim Assist OFF.");
                break;
            case 8: self maxix_a_disable_aimbot(); break;
            default: self maxix_a_go_back(); return;
        }
        self maxix_a_draw_menu(false);
        return;
    }

    if (p == "aimbot_cfg")
    {
        switch (idx)
        {
            case 0: self maxix_a_cycle_aim_part(); break;
            case 1: self maxix_a_cycle_aim_act(); break;
            case 2: self maxix_a_cycle_aim_fov(); break;
            case 3: self maxix_a_toggle_aim_vis(); break;
            case 4:
                cur = getDvarInt("aimassist_enabled");
                SetDvar("aimassist_enabled", !cur);
                if (!cur) self iPrintLn("^2[MAXIX AIMBOT]^7 Aim Assist ON.");
                else self iPrintLn("^2[MAXIX AIMBOT]^7 Aim Assist OFF.");
                break;
            case 5: self maxix_a_disable_aimbot(); break;
            default: self maxix_a_go_back(); return;
        }
        self maxix_a_draw_menu(false);
        return;
    }

    if (p == "economy")
    {
        switch (idx)
        {
            case 0: self maxix_a_give_cash(1000); break;
            case 1: self maxix_a_give_cash(5000); break;
            case 2: self maxix_a_set_max_cash(); break;
            case 3: self maxix_a_toggle_inf_cash(); break;
            case 4: self maxix_a_give_skill_points(1); break;
            case 5: self maxix_a_give_skill_points(5); break;
            case 6: self maxix_a_set_max_skill_points(); break;
            case 7: self maxix_a_max_all_upgrades(self); break;
            case 8: self maxix_a_give_teeth(50); break;
            case 9: self maxix_a_unlock_armory_teeth(); break;
            default: self maxix_a_go_back(); return;
        }
        self maxix_a_draw_menu(false);
        return;
    }

    if (p == "weapons")
    {
        switch (idx)
        {
            case 0: self maxix_a_toggle_inf_ammo(); break;
            case 1: self maxix_a_toggle_bottomless(); break;
            case 2: self maxix_a_toggle_expl_bullets(); break;
            case 3: self maxix_a_toggle_tp_gun(); break;
            case 4: self maxix_a_toggle_norecoil(); break;
            case 5: self maxix_a_toggle_supermelee(); break;
            case 6: self maxix_a_refill_ammo(); self iPrintLn("^2[MAXIX ALIEN]^7 All weapons refilled."); break;
            case 7: self.maxix_a_armory_page = 0; self maxix_a_refresh_armory(); self.maxix_a_page = "alien_armory"; self.maxix_a_cursor = 0; break;
            case 8: self.maxix_a_page = "heavy_weapons"; self.maxix_a_cursor = 0; break;
            case 9:
                w = self GetCurrentWeapon();
                if (isDefined(w) && w != "none") { self DropItem(w); self iPrintLn("^2[MAXIX ALIEN]^7 Dropped: " + w); }
                break;
            case 10: self maxix_a_disable_weapon_mods(); break;
            default: self maxix_a_go_back(); return;
        }
        self maxix_a_draw_menu(false);
        return;
    }

    if (p == "heavy_weapons")
    {
        switch (idx)
        {
            case 0: self maxix_a_toggle_rocket_gun(); break;
            case 1: self maxix_a_toggle_vanguard_gun(); break;
            case 2: self maxix_a_give_weapon("iw6_alienminigun4_mp"); break;
            case 3: self maxix_a_give_weapon("iw6_alienmk324_mp"); break;
            case 4: self maxix_a_give_weapon("iw6_alienmaaws_mp"); break;
            case 5: self maxix_a_give_weapon("iw6_alienpanzerfaust3_mp"); break;
            case 6: self maxix_a_give_weapon("iw6_aliendlc11_mp"); break;
            case 7: self maxix_a_give_weapon("iw6_aliendlc11fi_mp"); break;
            case 8: self maxix_a_give_weapon("iw6_aliendlc11li_mp"); break;
            case 9: self maxix_a_give_weapon("iw6_aliendlc11sp_mp"); break;
            default: self maxix_a_go_back(); return;
        }
        self maxix_a_draw_menu(false);
        return;
    }

    if (p == "alien_armory")
    {
        if (idx >= self.maxix_a_armory_map.size) { self maxix_a_draw_menu(false); return; }
        mv = self.maxix_a_armory_map[idx];
        if (mv >= 0 && mv < self.maxix_a_armory_list.size) self maxix_a_give_weapon(self.maxix_a_armory_list[mv]);
        else if (mv == -1) { self.maxix_a_armory_page--; self.maxix_a_cursor = 0; }
        else if (mv == -2) { self.maxix_a_armory_page++; self.maxix_a_cursor = 0; }
        else if (mv == -3) { self maxix_a_refresh_armory(); self.maxix_a_cursor = 0; }
        else { self maxix_a_go_back(); return; }
        self maxix_a_draw_menu(false);
        return;
    }

    if (p == "drill_hive")
    {
        switch (idx)
        {
            case 0: self maxix_a_toggle_god_drill(); break;
            case 1: self maxix_a_repair_drill(); break;
            case 2: self maxix_a_tp_to_drill(); break;
            case 3: self maxix_a_print_drill_info(); break;
            case 4: self maxix_a_print_hive_info(); break;
            case 5: self maxix_a_disable_drill_mods(); break;
            default: self maxix_a_go_back(); return;
        }
        self maxix_a_draw_menu(false);
        return;
    }

    if (p == "cryptids")
    {
        switch (idx)
        {
            case 0: self maxix_a_toggle_esp(); break;
            case 1: self maxix_a_cycle_esp_color(); break;
            case 2: self maxix_a_toggle_killaura(); break;
            case 3: self maxix_a_kill_all_aliens(); break;
            case 4: self maxix_a_toggle_freeze_aliens(); break;
            case 5: self maxix_a_tp_aliens_front(); break;
            case 6: self maxix_a_pull_aliens_aim(); break;
            case 7: self maxix_a_toggle_oneshot(); break;
            case 8: self maxix_a_count_aliens(); break;
            case 9: self maxix_a_disable_cryptid_mods(); break;
            default: self maxix_a_go_back(); return;
        }
        self maxix_a_draw_menu(false);
        return;
    }

    if (p == "movement")
    {
        switch (idx)
        {
            case 0: self maxix_a_toggle_noclip(); break;
            case 1: self maxix_a_toggle_ufo(); break;
            case 2: self maxix_a_toggle_jetpack(); break;
            case 3: self maxix_a_toggle_multijump(); break;
            case 4: self maxix_a_toggle_moon(); break;
            case 5: SetDvar("jump_height", 120); self iPrintLn("^2[MAXIX ALIEN]^7 Super Jump Height: 120"); break;
            case 6: self.moveSpeedScaler = 1.5; self maps\mp\gametypes\_weapons::updateMoveSpeedScale(); self iPrintLn("^2[MAXIX ALIEN]^7 Speed x1.5"); break;
            case 7: self.moveSpeedScaler = 2.0; self maps\mp\gametypes\_weapons::updateMoveSpeedScale(); self iPrintLn("^2[MAXIX ALIEN]^7 Speed x2.0"); break;
            case 8: self.maxix_a_saved_origin = self.origin; self iPrintLn("^2[MAXIX ALIEN]^7 Position saved."); break;
            case 9: if (isDefined(self.maxix_a_saved_origin)) { self SetOrigin(self.maxix_a_saved_origin); self SetVelocity((0,0,0)); } else self iPrintLn("^3[MAXIX ALIEN]^7 No saved position."); break;
            case 10: self maxix_a_restore_movement(); break;
            default: self maxix_a_go_back(); return;
        }
        self maxix_a_draw_menu(false);
        return;
    }

    if (p == "perks")
    {
        perk_list = ["specialty_fastreload", "specialty_quickdraw", "specialty_lightweight", "specialty_marathon", "specialty_stalker", "specialty_regenfaster", "specialty_bulletaccuracy"];
        if (idx == 0) self maxix_a_give_all_perks();
        else if (idx >= 1 && idx <= perk_list.size)
        {
            pk = perk_list[idx - 1];
            self givePerk(pk, false);
            self.maxix_a_perks[pk] = true;
            self iPrintLn("^2[MAXIX ALIEN]^7 Perk granted: " + pk);
        }
        else if (idx == 8) self maxix_a_clear_perks();
        else { self maxix_a_go_back(); return; }
        self maxix_a_draw_menu(false);
        return;
    }

    if (p == "players")
    {
        switch (idx)
        {
            case 0: self.maxix_a_page = "player_select"; self.maxix_a_cursor = 0; break;
            case 1: self maxix_a_all_players_action("heal"); break;
            case 2: self maxix_a_revive_all_players(); break;
            case 3: self maxix_a_all_players_action("cash"); break;
            case 4: self maxix_a_all_players_action("points"); break;
            case 5: self maxix_a_all_players_action("upgrades"); break;
            case 6: self maxix_a_all_players_action("god"); break;
            case 7: self maxix_a_all_players_action("tp"); break;
            case 8: self maxix_a_list_players(); break;
            default: self maxix_a_go_back(); return;
        }
        self maxix_a_draw_menu(false);
        return;
    }

    if (p == "player_select")
    {
        if (idx < self.maxix_a_player_list.size)
        {
            self.maxix_a_selected_player = self.maxix_a_player_list[idx];
            self.maxix_a_page = "player_actions";
            self.maxix_a_cursor = 0;
            self maxix_a_draw_menu(false);
            return;
        }
        self maxix_a_go_back();
        return;
    }

    if (p == "player_actions")
    {
        tgt = self.maxix_a_selected_player;
        if (!isDefined(tgt) || !isPlayer(tgt))
        {
            self iPrintLn("^3[MAXIX CO-OP]^7 Target disconnected.");
            self maxix_a_go_back();
            return;
        }
        switch (idx)
        {
            case 0:
                if (isDefined(tgt.inLastStand) && tgt.inLastStand)
                    maps\mp\alien\_laststand::medic_revive(self, tgt);
                if (isAlive(tgt) && isDefined(tgt.maxhealth)) tgt.health = tgt.maxhealth;
                self iPrintLn("^2[MAXIX CO-OP]^7 Healed & revived " + tgt.name);
                break;
            case 1:
                tgt maps\mp\alien\_persistence::give_player_currency(10000, undefined, undefined, true);
                self iPrintLn("^2[MAXIX CO-OP]^7 +$10,000 given to " + tgt.name);
                break;
            case 2:
                tgt maps\mp\alien\_persistence::give_player_points(10);
                self iPrintLn("^2[MAXIX CO-OP]^7 +10 Skill Points given to " + tgt.name);
                break;
            case 3:
                self maxix_a_max_all_upgrades(tgt);
                break;
            case 4:
                if (isAlive(tgt)) { tgt.maxhealth = 99999; tgt.health = 99999; }
                self iPrintLn("^2[MAXIX CO-OP]^7 God Health (99999) given to " + tgt.name);
                break;
            case 5:
                self maxix_a_give_self_revives(tgt, 5);
                break;
            case 6:
                if (isAlive(tgt)) { self SetOrigin(tgt.origin + (36, 0, 10)); self SetVelocity((0,0,0)); }
                self iPrintLn("^2[MAXIX CO-OP]^7 Teleported to " + tgt.name);
                break;
            case 7:
                if (tgt != self && isAlive(tgt)) { tgt SetOrigin(self.origin + (40, 0, 10)); tgt SetVelocity((0,0,0)); }
                self iPrintLn("^2[MAXIX CO-OP]^7 Summoned " + tgt.name);
                break;
            default: self maxix_a_go_back(); return;
        }
        self maxix_a_draw_menu(false);
        return;
    }

    if (p == "visuals")
    {
        switch (idx)
        {
            case 0: SetDvar("camera_thirdPerson", !getDvarInt("camera_thirdPerson")); break;
            case 1: SetDvar("cg_drawGun", !getDvarInt("cg_drawGun")); break;
            case 2: SetDvar("cg_fov", 90); break;
            case 3: SetDvar("cg_fov", 100); break;
            case 4: SetDvar("cg_fov", 110); break;
            case 5: SetDvar("cg_fov", 120); break;
            case 6: SetDvar("r_fullbright", !getDvarInt("r_fullbright")); break;
            case 7: SetDvar("cg_laserForceOn", !getDvarInt("cg_laserForceOn")); break;
            case 8:
                self.maxix_a_thermal = !self.maxix_a_thermal;
                if (self.maxix_a_thermal) self ThermalVisionOn(); else self ThermalVisionOff();
                break;
            case 9: self maxix_a_restore_visuals(); break;
            default: self maxix_a_go_back(); return;
        }
        self maxix_a_draw_menu(false);
        return;
    }

    if (p == "extinction")
    {
        switch (idx)
        {
            case 0: executecommand("unlockstats"); self maxix_a_unlock_armory_teeth(); self iPrintLn("^2[MAXIX ALIEN]^7 Extinction Unlock All applied!"); break;
            case 1: self maxix_a_set_alien_prestige(25); break;
            case 2: self maxix_a_set_alien_rank(31); break;
            case 3: self maxix_a_add_score(100000); break;
            case 4: SetSlowMotion(0.5, 0.5, 0.25); SetDvar("timescale", 0.5); self iPrintLn("^2[MAXIX ALIEN]^7 Slow Motion x0.5"); break;
            case 5: SetSlowMotion(1.0, 1.0, 0.25); SetDvar("timescale", 1.0); self iPrintLn("^2[MAXIX ALIEN]^7 Normal Speed x1.0"); break;
            case 6: SetSlowMotion(1.5, 1.5, 0.25); SetDvar("timescale", 1.5); self iPrintLn("^2[MAXIX ALIEN]^7 Turbo Speed x1.5"); break;
            case 7: self maxix_a_safe_restart("fast_restart"); return;
            case 8: self maxix_a_safe_restart("map_restart"); return;
            case 9: self maxix_a_refresh_hud(); return;
            case 10: self maxix_a_restore_all(); break;
            default: self maxix_a_go_back(); return;
        }
        self maxix_a_draw_menu(false);
        return;
    }

    if (p == "themes")
    {
        switch (idx)
        {
            case 0: self maxix_a_apply_theme("biogreen", false); break;
            case 1: self maxix_a_apply_theme("cryptid", false); break;
            case 2: self maxix_a_apply_theme("venom", false); break;
            case 3: self maxix_a_apply_theme("crimson", false); break;
            case 4: self maxix_a_apply_theme("plasma", false); break;
            case 5: self maxix_a_apply_theme("orange", false); break;
            case 6: self maxix_a_apply_theme("ghost", false); break;
            case 7: self maxix_a_toggle_rainbow(!self.maxix_a_rainbow, false); break;
            default: self maxix_a_go_back(); return;
        }
        self maxix_a_draw_menu(false);
        return;
    }

    if (p == "language")
    {
        switch (idx)
        {
            case 0: self maxix_a_set_language("en"); return;
            case 1: self maxix_a_set_language("fr"); return;
            default: self maxix_a_go_back(); return;
        }
    }
}

/* --------------------- CRYPTID AIMBOT ENGINE --------------------------- */

maxix_a_toggle_aimbot()
{
    if (self.maxix_a_aimbot)
    {
        self maxix_a_disable_aimbot();
        return;
    }
    self.maxix_a_aimbot = true;
    self notify("maxix_a_stop_aim");
    self thread maxix_a_aimbot_loop();
    self thread maxix_a_aimbot_unfair_loop();
    self iPrintLn("^2[MAXIX AIMBOT]^7 Cryptid Aimbot ON (" + self.maxix_a_aim_style + " | " + self.maxix_a_aim_part + " | FOV " + self.maxix_a_aim_fov + ")");
}

maxix_a_disable_aimbot()
{
    self.maxix_a_aimbot = false;
    self notify("maxix_a_stop_aim");
    self iPrintLn("^2[MAXIX AIMBOT]^7 Cryptid Aimbot OFF.");
}

maxix_a_set_aim_style(style_name, smooth_val)
{
    self.maxix_a_aim_style = style_name;
    self.maxix_a_aim_smooth = smooth_val;
    if (style_name == "unfair" || style_name == "rage")
    {
        self.maxix_a_aim_fov = 180;
        self.maxix_a_aim_act = "always";
        self.maxix_a_aim_vis = false;
    }
    if (!self.maxix_a_aimbot)
        self maxix_a_toggle_aimbot();
    else
        self iPrintLn("^2[MAXIX AIMBOT]^7 Style: " + style_name + " (FOV " + self.maxix_a_aim_fov + " | " + self.maxix_a_aim_act + ")");
}

maxix_a_cycle_aim_part()
{
    if (self.maxix_a_aim_part == "head") self.maxix_a_aim_part = "chest";
    else if (self.maxix_a_aim_part == "chest") self.maxix_a_aim_part = "body";
    else self.maxix_a_aim_part = "head";
    self iPrintLn("^2[MAXIX AIMBOT]^7 Aim Part: " + self.maxix_a_aim_part);
}

maxix_a_cycle_aim_act()
{
    if (self.maxix_a_aim_act == "ads") self.maxix_a_aim_act = "always";
    else self.maxix_a_aim_act = "ads";
    self iPrintLn("^2[MAXIX AIMBOT]^7 Activation: " + self.maxix_a_aim_act);
}

maxix_a_cycle_aim_fov()
{
    if (self.maxix_a_aim_fov == 35) self.maxix_a_aim_fov = 70;
    else if (self.maxix_a_aim_fov == 70) self.maxix_a_aim_fov = 110;
    else if (self.maxix_a_aim_fov == 110) self.maxix_a_aim_fov = 180;
    else self.maxix_a_aim_fov = 35;
    self iPrintLn("^2[MAXIX AIMBOT]^7 Aimbot FOV: " + self.maxix_a_aim_fov + " deg");
}

maxix_a_toggle_aim_vis()
{
    self.maxix_a_aim_vis = !self.maxix_a_aim_vis;
    if (self.maxix_a_aim_vis) self iPrintLn("^2[MAXIX AIMBOT]^7 Visibility Check ON.");
    else self iPrintLn("^2[MAXIX AIMBOT]^7 Visibility Check OFF (Through walls).");
}

maxix_a_get_cryptid_aim_point(ag)
{
    pt = undefined;
    if (self.maxix_a_aim_part == "head")
    {
        pt = ag GetTagOrigin("j_head");
        if (!isDefined(pt)) pt = ag GetTagOrigin("j_spineupper");
        if (!isDefined(pt)) pt = ag.origin + (0, 0, 34);
        return pt;
    }
    if (self.maxix_a_aim_part == "chest")
    {
        pt = ag GetTagOrigin("j_spineupper");
        if (!isDefined(pt)) pt = ag.origin + (0, 0, 26);
        return pt;
    }
    return ag.origin + (0, 0, 22);
}

maxix_a_find_best_cryptid()
{
    aliens = self maxix_a_get_live_aliens();
    if (aliens.size == 0) return undefined;

    eye = self getEye();
    if (!isDefined(eye)) eye = self.origin + (0, 0, 56);
    cur_ang = self GetPlayerAngles();
    best = undefined;
    best_score = 999999;

    for (i = 0; i < aliens.size; i++)
    {
        ag = aliens[i];
        if (!isDefined(ag) || !isAlive(ag) || !isDefined(ag.origin)) continue;

        pt = self maxix_a_get_cryptid_aim_point(ag);
        if (self.maxix_a_aim_vis && self.maxix_a_aim_style != "unfair")
        {
            if (!SightTracePassed(eye, pt, false, self))
                continue;
        }

        des = VectorToAngles(pt - eye);
        dp = abs(AngleClamp180(des[0] - cur_ang[0]));
        dy = abs(AngleClamp180(des[1] - cur_ang[1]));
        ang_err = dp + dy;

        if (self.maxix_a_aim_fov < 180 && ang_err > self.maxix_a_aim_fov)
            continue;

        dist = Distance(eye, pt);
        score = ang_err + (dist * 0.008);
        if (score < best_score)
        {
            best_score = score;
            best = ag;
        }
    }
    return best;
}

maxix_a_aimbot_loop()
{
    self endon("disconnect");
    self endon("maxix_a_stop_aim");
    level endon("game_ended");

    for (;;)
    {
        if (self.maxix_a_aimbot && self.maxix_a_aim_style != "unfair" && isAlive(self) && !self.maxix_a_open)
        {
            should_aim = true;
            if (self.maxix_a_aim_act == "ads" && !self adsButtonPressed())
                should_aim = false;

            if (should_aim)
            {
                tgt = self maxix_a_find_best_cryptid();
                if (isDefined(tgt) && isDefined(tgt.origin))
                {
                    pt = self maxix_a_get_cryptid_aim_point(tgt);
                    eye = self getEye();
                    if (!isDefined(eye)) eye = self.origin + (0, 0, 56);
                    des = VectorToAngles(pt - eye);
                    cur = self GetPlayerAngles();

                    dp = AngleClamp180(des[0] - cur[0]);
                    dy = AngleClamp180(des[1] - cur[1]);

                    sm = self.maxix_a_aim_smooth;
                    if (self.maxix_a_aim_style == "snap" || self.maxix_a_aim_style == "rage") sm = 1.0;

                    new_p = cur[0] + (dp * sm);
                    new_y = cur[1] + (dy * sm);
                    self SetPlayerAngles((new_p, new_y, 0));

                    if (self.maxix_a_aim_style == "rage" && (abs(dp) + abs(dy)) < 15)
                    {
                        dmg = 99999;
                        if (isDefined(tgt.health) && tgt.health > dmg) dmg = tgt.health + 9999;
                        tgt DoDamage(dmg, pt, self, self, "MOD_RIFLE_BULLET");
                    }
                }
            }
        }
        wait 0.05;
    }
}

maxix_a_find_silent_cryptid()
{
    aliens = self maxix_a_get_live_aliens();
    if (aliens.size == 0) return undefined;

    eye = self getEye();
    if (!isDefined(eye)) eye = self.origin + (0, 0, 56);
    cur_ang = self GetPlayerAngles();
    best = undefined;
    best_score = 999999;

    for (i = 0; i < aliens.size; i++)
    {
        ag = aliens[i];
        if (!isDefined(ag) || !isAlive(ag) || !isDefined(ag.origin)) continue;

        pt = self maxix_a_get_cryptid_aim_point(ag);
        des = VectorToAngles(pt - eye);
        dp = abs(AngleClamp180(des[0] - cur_ang[0]));
        dy = abs(AngleClamp180(des[1] - cur_ang[1]));
        ang_err = dp + dy;

        if (self.maxix_a_aim_fov < 180 && ang_err > self.maxix_a_aim_fov)
            continue;
        if (self.maxix_a_aim_vis && !SightTracePassed(eye, pt, false, self))
            continue;

        dist = Distance(eye, pt);
        score = (ang_err * 2.0) + (dist * 0.01);
        if (score < best_score)
        {
            best_score = score;
            best = ag;
        }
    }
    return best;
}

maxix_a_aimbot_unfair_loop()
{
    self endon("disconnect");
    self endon("maxix_a_stop_aim");
    level endon("game_ended");

    for (;;)
    {
        self waittill("weapon_fired");
        if (!self.maxix_a_aimbot || self.maxix_a_aim_style != "unfair" || !isAlive(self) || self.maxix_a_open)
            continue;
        if (self.maxix_a_aim_act == "ads" && !self adsButtonPressed())
            continue;

        tgt = self maxix_a_find_silent_cryptid();
        if (isDefined(tgt) && isAlive(tgt))
        {
            pt = self maxix_a_get_cryptid_aim_point(tgt);
            dmg = 999999;
            if (isDefined(tgt.health) && tgt.health > dmg) dmg = tgt.health + 99999;
            tgt DoDamage(dmg, pt, self, self, "MOD_RIFLE_BULLET");
        }
    }
}

/* --------------------- ALIEN CORE ENGINES ------------------------------ */

maxix_a_super_soldier()
{
    if (!self.maxix_a_god) self maxix_a_toggle_god();
    if (!self.maxix_a_inf_ammo) self maxix_a_toggle_inf_ammo();
    if (!self.maxix_a_god_drill) self maxix_a_toggle_god_drill();
    if (!self.maxix_a_norecoil) self maxix_a_toggle_norecoil();
    if (!self.maxix_a_autorevive) self maxix_a_toggle_autorevive();
    self maxix_a_set_max_cash();
    self maxix_a_set_max_skill_points();
    self maxix_a_max_all_upgrades(self);
    self maxix_a_give_all_perks();
    self maxix_a_give_self_revives(self, 5);
    self iPrintLn("^2[MAXIX ALIEN]^7 SUPER EXTINCTION SOLDIER ACTIVE!");
}

maxix_a_toggle_god()
{
    SetDvar("sv_cheats", 1);
    wait 0.05;
    executecommand("god");
    wait 0.10;
    self.maxix_a_god = !self.maxix_a_god;
    if (self.maxix_a_god) self iPrintLn("^2[MAXIX ALIEN]^7 God Mode ON.");
    else self iPrintLn("^2[MAXIX ALIEN]^7 God Mode OFF.");
}

maxix_a_toggle_autoheal()
{
    if (self.maxix_a_autoheal)
    {
        self.maxix_a_autoheal = false;
        self notify("maxix_a_stop_heal");
        self iPrintLn("^2[MAXIX ALIEN]^7 Auto Heal OFF.");
        return;
    }
    self.maxix_a_autoheal = true;
    self thread maxix_a_autoheal_loop();
    self iPrintLn("^2[MAXIX ALIEN]^7 Auto Heal ON.");
}

maxix_a_autoheal_loop()
{
    self endon("disconnect");
    self endon("maxix_a_stop_heal");
    level endon("game_ended");
    for (;;)
    {
        if (isAlive(self) && isDefined(self.maxhealth) && self.health < self.maxhealth)
            self.health = self.maxhealth;
        wait 0.10;
    }
}

maxix_a_toggle_autorevive()
{
    if (self.maxix_a_autorevive)
    {
        self.maxix_a_autorevive = false;
        self notify("maxix_a_stop_autorev");
        self iPrintLn("^2[MAXIX ALIEN]^7 Auto Self-Revive OFF.");
        return;
    }
    self.maxix_a_autorevive = true;
    self thread maxix_a_autorevive_loop();
    self iPrintLn("^2[MAXIX ALIEN]^7 Auto Self-Revive ON!");
}

maxix_a_autorevive_loop()
{
    self endon("disconnect");
    self endon("maxix_a_stop_autorev");
    level endon("game_ended");
    for (;;)
    {
        if (isDefined(self.inLastStand) && self.inLastStand)
        {
            maps\mp\alien\_laststand::medic_revive(self, self);
            if (isDefined(self.maxhealth)) self.health = self.maxhealth;
        }
        wait 0.25;
    }
}

maxix_a_toggle_nofall()
{
    cur = getDvarInt("jump_enableFallDamage");
    SetDvar("jump_enableFallDamage", !cur);
    self.maxix_a_nofall = (cur != 0);
}

maxix_a_toggle_invis()
{
    self.maxix_a_invis = !self.maxix_a_invis;
    if (self.maxix_a_invis) { self Hide(); self iPrintLn("^2[MAXIX ALIEN]^7 Invisibility ON."); }
    else { self Show(); self iPrintLn("^2[MAXIX ALIEN]^7 Invisibility OFF."); }
}

maxix_a_toggle_notarget()
{
    self.maxix_a_notarget = !self.maxix_a_notarget;
    self.ignoreme = self.maxix_a_notarget;
    if (self.maxix_a_notarget) self iPrintLn("^2[MAXIX ALIEN]^7 No Target ON.");
    else self iPrintLn("^2[MAXIX ALIEN]^7 No Target OFF.");
}

maxix_a_give_self_revives(target, count)
{
    maps\mp\alien\_laststand::give_lastStand(target, count);
    self iPrintLn("^2[MAXIX ALIEN]^7 +" + count + " Self-Revives granted to " + target.name + "!");
}

maxix_a_revive_all_players()
{
    if (!isDefined(level.players)) return;
    rev = 0;
    for (i = 0; i < level.players.size; i++)
    {
        p = level.players[i];
        if (!isDefined(p) || !isPlayer(p)) continue;
        if (isDefined(p.inLastStand) && p.inLastStand)
        {
            maps\mp\alien\_laststand::medic_revive(self, p);
            rev++;
        }
        if (isAlive(p) && isDefined(p.maxhealth))
            p.health = p.maxhealth;
    }
    self iPrintLn("^2[MAXIX CO-OP]^7 Revived " + rev + " downed players & healed squad!");
}

maxix_a_restore_self()
{
    if (self.maxix_a_god) self maxix_a_toggle_god();
    if (self.maxix_a_autoheal) self maxix_a_toggle_autoheal();
    if (self.maxix_a_autorevive) self maxix_a_toggle_autorevive();
    if (self.maxix_a_invis) { self Show(); self.maxix_a_invis = false; }
    if (self.maxix_a_notarget) { self.ignoreme = false; self.maxix_a_notarget = false; }
    if (isDefined(self.maxix_a_orig_maxhealth)) { self.maxhealth = self.maxix_a_orig_maxhealth; self.health = self.maxhealth; }
    if (isDefined(self.maxix_a_orig_fall) && self.maxix_a_orig_fall != "") SetDvar("jump_enableFallDamage", self.maxix_a_orig_fall);
    self iPrintLn("^2[MAXIX ALIEN]^7 Self settings restored.");
}

/* --------------------- ECONOMY: CASH / SKILLS / TEETH ------------------ */

maxix_a_give_cash(amount)
{
    self maps\mp\alien\_persistence::give_player_currency(amount, undefined, undefined, true);
    self iPrintLn("^2[MAXIX ALIEN]^7 +$" + amount + " cash granted!");
}

maxix_a_set_max_cash()
{
    self maps\mp\alien\_persistence::set_player_max_currency(60000);
    self maps\mp\alien\_persistence::set_player_currency(60000);
    self iPrintLn("^2[MAXIX ALIEN]^7 Cash set to $60,000 MAX!");
}

maxix_a_toggle_inf_cash()
{
    if (self.maxix_a_inf_cash)
    {
        self.maxix_a_inf_cash = false;
        self notify("maxix_a_stop_cash");
        self iPrintLn("^2[MAXIX ALIEN]^7 Infinite Cash OFF.");
        return;
    }
    self.maxix_a_inf_cash = true;
    self thread maxix_a_inf_cash_loop();
    self iPrintLn("^2[MAXIX ALIEN]^7 Infinite Cash ON!");
}

maxix_a_inf_cash_loop()
{
    self endon("disconnect");
    self endon("maxix_a_stop_cash");
    level endon("game_ended");
    for (;;)
    {
        if (isAlive(self))
        {
            self maps\mp\alien\_persistence::set_player_max_currency(60000);
            self maps\mp\alien\_persistence::set_player_currency(60000);
        }
        wait 0.50;
    }
}

maxix_a_give_skill_points(amount)
{
    self maps\mp\alien\_persistence::give_player_points(amount);
    self iPrintLn("^2[MAXIX ALIEN]^7 +" + amount + " Skill Points granted!");
}

maxix_a_set_max_skill_points()
{
    self maps\mp\alien\_persistence::set_player_points(50);
    self iPrintLn("^2[MAXIX ALIEN]^7 Skill Points set to 50!");
}

maxix_a_max_all_upgrades(target)
{
    target maps\mp\alien\_persistence::set_perk_0_level(4);
    target maps\mp\alien\_persistence::set_perk_1_level(4);
    target maps\mp\alien\_persistence::set_dpad_up_level(4);
    target maps\mp\alien\_persistence::set_dpad_down_level(4);
    target maps\mp\alien\_persistence::set_dpad_left_level(4);
    target maps\mp\alien\_persistence::set_dpad_right_level(4);
    self iPrintLn("^2[MAXIX ALIEN]^7 All 6 upgrades maxed to Level 4!");
}

maxix_a_give_teeth(amount)
{
    self maps\mp\alien\_persistence::give_player_tokens(amount, true);
    self iPrintLn("^2[MAXIX ALIEN]^7 +" + amount + " Extinction Teeth granted!");
}

maxix_a_unlock_armory_teeth()
{
    executecommand("setReservedPlayerDataInt extinction_purchase_flags -1");
    executecommand("setReservedPlayerDataInt extinction_tokens 5000");
    executecommand("uploadStats");
    self iPrintLn("^2[MAXIX ALIEN]^7 5,000 Teeth + All Armory upgrades unlocked!");
}

/* --------------------- WEAPONS & ALIEN ARMORY -------------------------- */

maxix_a_refill_ammo()
{
    weapons = self GetWeaponsListAll();
    if (!isDefined(weapons)) return;
    for (i = 0; i < weapons.size; i++)
    {
        w = weapons[i];
        if (!isDefined(w) || w == "none") continue;
        cm = WeaponClipSize(w);
        sm = WeaponMaxAmmo(w);
        if (isDefined(cm) && cm > 0)
        {
            if (isSubStr(w, "akimbo"))
            {
                self SetWeaponAmmoClip(w, cm, "left");
                self SetWeaponAmmoClip(w, cm, "right");
            }
            else self SetWeaponAmmoClip(w, cm);
        }
        if (isDefined(sm) && sm >= 0) self SetWeaponAmmoStock(w, sm);
    }
}

maxix_a_toggle_inf_ammo()
{
    if (self.maxix_a_inf_ammo)
    {
        self.maxix_a_inf_ammo = false;
        self notify("maxix_a_stop_ammo");
        self iPrintLn("^2[MAXIX ALIEN]^7 Infinite Ammo OFF.");
        return;
    }
    self.maxix_a_inf_ammo = true;
    self thread maxix_a_inf_ammo_loop();
    self iPrintLn("^2[MAXIX ALIEN]^7 Infinite Ammo ON.");
}

maxix_a_inf_ammo_loop()
{
    self endon("disconnect");
    self endon("maxix_a_stop_ammo");
    level endon("game_ended");
    for (;;)
    {
        if (isAlive(self)) self maxix_a_refill_ammo();
        wait 0.25;
    }
}

maxix_a_toggle_bottomless()
{
    if (self.maxix_a_bottomless)
    {
        self.maxix_a_bottomless = false;
        self notify("maxix_a_stop_bottomless");
        self iPrintLn("^2[MAXIX ALIEN]^7 Bottomless Clip OFF.");
        return;
    }
    self.maxix_a_bottomless = true;
    self thread maxix_a_bottomless_loop();
    self iPrintLn("^2[MAXIX ALIEN]^7 Bottomless Clip ON!");
}

maxix_a_bottomless_loop()
{
    self endon("disconnect");
    self endon("maxix_a_stop_bottomless");
    level endon("game_ended");
    for (;;)
    {
        self waittill("weapon_fired");
        if (!self.maxix_a_bottomless || !isAlive(self)) continue;
        w = self GetCurrentWeapon();
        if (!isDefined(w) || w == "none") continue;
        cm = WeaponClipSize(w);
        if (isDefined(cm) && cm > 0) self SetWeaponAmmoClip(w, cm);
    }
}

maxix_a_toggle_expl_bullets()
{
    if (self.maxix_a_expl_bullets)
    {
        self.maxix_a_expl_bullets = false;
        self notify("maxix_a_stop_expl");
        self iPrintLn("^2[MAXIX ALIEN]^7 Explosive Bullets OFF.");
        return;
    }
    self.maxix_a_expl_bullets = true;
    self thread maxix_a_expl_loop();
    self iPrintLn("^2[MAXIX ALIEN]^7 Explosive Bullets ON!");
}

maxix_a_expl_loop()
{
    self endon("disconnect");
    self endon("maxix_a_stop_expl");
    level endon("game_ended");
    for (;;)
    {
        self waittill("weapon_fired");
        if (!self.maxix_a_expl_bullets || !isAlive(self) || self.maxix_a_open) continue;
        s = self getEye();
        if (!isDefined(s)) s = self.origin + (0, 0, 56);
        e = s + (AnglesToForward(self GetPlayerAngles()) * 8000);
        tr = BulletTrace(s, e, true, self);
        if (isDefined(tr) && isDefined(tr["position"]))
        {
            if (isDefined(level.maxix_a_fx_impact)) PlayFX(level.maxix_a_fx_impact, tr["position"]);
            RadiusDamage(tr["position"], 170, 350, 60, self, "MOD_EXPLOSIVE");
        }
    }
}

maxix_a_toggle_tp_gun()
{
    if (self.maxix_a_tp_gun)
    {
        self.maxix_a_tp_gun = false;
        self notify("maxix_a_stop_tpgun");
        self iPrintLn("^2[MAXIX ALIEN]^7 Teleport Gun OFF.");
        return;
    }
    self.maxix_a_tp_gun = true;
    self thread maxix_a_tp_gun_loop();
    self iPrintLn("^2[MAXIX ALIEN]^7 Teleport Gun ON!");
}

maxix_a_tp_gun_loop()
{
    self endon("disconnect");
    self endon("maxix_a_stop_tpgun");
    level endon("game_ended");
    for (;;)
    {
        self waittill("weapon_fired");
        if (!self.maxix_a_tp_gun || !isAlive(self) || self.maxix_a_open) continue;
        s = self getEye();
        if (!isDefined(s)) s = self.origin + (0, 0, 56);
        fwd = AnglesToForward(self GetPlayerAngles());
        tr = BulletTrace(s, s + (fwd * 8000), false, self);
        if (isDefined(tr) && isDefined(tr["position"]))
        {
            self SetOrigin(tr["position"] - (fwd * 28) + (0, 0, 12));
            self SetVelocity((0, 0, 0));
        }
    }
}

maxix_a_toggle_norecoil()
{
    self.maxix_a_norecoil = !self.maxix_a_norecoil;
    if (self.maxix_a_norecoil)
    {
        self Player_RecoilScaleOn(0);
        self SetSpreadOverride(1);
        self iPrintLn("^2[MAXIX ALIEN]^7 No Recoil & No Spread ON!");
    }
    else
    {
        self Player_RecoilScaleOff();
        self ResetSpreadOverride();
        self iPrintLn("^2[MAXIX ALIEN]^7 No Recoil & No Spread OFF.");
    }
}

maxix_a_toggle_supermelee()
{
    self.maxix_a_supermelee = !self.maxix_a_supermelee;
    if (self.maxix_a_supermelee)
    {
        SetDvar("player_meleeRange", 999);
        self iPrintLn("^2[MAXIX ALIEN]^7 Super Melee Range ON!");
    }
    else
    {
        if (isDefined(self.maxix_a_orig_melee) && self.maxix_a_orig_melee != "")
            SetDvar("player_meleeRange", self.maxix_a_orig_melee);
        else
            SetDvar("player_meleeRange", 64);
        self iPrintLn("^2[MAXIX ALIEN]^7 Super Melee Range OFF.");
    }
}

maxix_a_refresh_armory()
{
    self.maxix_a_armory_list = [];
    if (isDefined(level.weaponList) && level.weaponList.size > 0)
    {
        for (i = 0; i < level.weaponList.size; i++)
        {
            w = level.weaponList[i];
            if (isDefined(w) && w != "none")
                self.maxix_a_armory_list[self.maxix_a_armory_list.size] = w;
        }
    }
    else
    {
        defaults = ["iw6_alienminigun4_mp", "iw6_alienmk324_mp", "iw6_alienmaaws_mp", "iw6_alienpanzerfaust3_mp", "iw6_aliendlc11_mp", "iw6_aliendlc11fi_mp", "iw6_aliendlc11li_mp", "iw6_alienm9a1_mp", "iw6_alienmagnum_mp", "iw6_alienp226_mp"];
        for (i = 0; i < defaults.size; i++)
            self.maxix_a_armory_list[i] = defaults[i];
    }
}

maxix_a_build_armory_items()
{
    if (self.maxix_a_armory_list.size == 0) self maxix_a_refresh_armory();
    items = [];
    self.maxix_a_armory_map = [];
    ps = 6;
    tot = self.maxix_a_armory_list.size;
    st = self.maxix_a_armory_page * ps;
    if (st >= tot && self.maxix_a_armory_page > 0) { self.maxix_a_armory_page = 0; st = 0; }
    en = st + ps;
    if (en > tot) en = tot;

    for (i = st; i < en; i++)
    {
        items[items.size] = maxix_a_clip_label(self.maxix_a_armory_list[i], 22);
        self.maxix_a_armory_map[self.maxix_a_armory_map.size] = i;
    }
    if (self.maxix_a_armory_page > 0) { items[items.size] = "< PREV PAGE"; self.maxix_a_armory_map[self.maxix_a_armory_map.size] = -1; }
    if (en < tot) { items[items.size] = "NEXT PAGE >"; self.maxix_a_armory_map[self.maxix_a_armory_map.size] = -2; }
    items[items.size] = "REFRESH LIST"; self.maxix_a_armory_map[self.maxix_a_armory_map.size] = -3;
    items[items.size] = "BACK"; self.maxix_a_armory_map[self.maxix_a_armory_map.size] = -4;
    return items;
}

maxix_a_give_weapon(w)
{
    if (!isDefined(w) || w == "none") return;
    self GiveWeapon(w);
    self GiveMaxAmmo(w);
    self SwitchToWeapon(w);
    self iPrintLn("^2[MAXIX ALIEN]^7 Equipped: " + w);
}

maxix_a_disable_weapon_mods()
{
    if (self.maxix_a_inf_ammo) self maxix_a_toggle_inf_ammo();
    if (self.maxix_a_bottomless) self maxix_a_toggle_bottomless();
    if (self.maxix_a_expl_bullets) self maxix_a_toggle_expl_bullets();
    if (self.maxix_a_tp_gun) self maxix_a_toggle_tp_gun();
    if (self.maxix_a_norecoil) self maxix_a_toggle_norecoil();
    if (self.maxix_a_supermelee) self maxix_a_toggle_supermelee();
    if (self.maxix_a_rocket_gun) self maxix_a_toggle_rocket_gun();
    if (self.maxix_a_vanguard_gun) self maxix_a_toggle_vanguard_gun();
}


maxix_a_toggle_rocket_gun()
{
    if (self.maxix_a_rocket_gun)
    {
        self.maxix_a_rocket_gun = false;
        self notify("maxix_a_stop_rocket");
        self iPrintLn("^2[MAXIX WEAPON]^7 Rocket Gun OFF.");
        return;
    }
    if (self.maxix_a_vanguard_gun) self maxix_a_toggle_vanguard_gun();
    self.maxix_a_rocket_gun = true;
    self thread maxix_a_magic_bullet_loop("iw6_alienmaaws_mp", "maxix_a_stop_rocket");
    self iPrintLn("^2[MAXIX WEAPON]^7 MAAWS Rocket Gun ON!");
}

maxix_a_toggle_vanguard_gun()
{
    if (self.maxix_a_vanguard_gun)
    {
        self.maxix_a_vanguard_gun = false;
        self notify("maxix_a_stop_vanguard");
        self iPrintLn("^2[MAXIX WEAPON]^7 Vanguard Missile Gun OFF.");
        return;
    }
    if (self.maxix_a_rocket_gun) self maxix_a_toggle_rocket_gun();
    self.maxix_a_vanguard_gun = true;
    self thread maxix_a_magic_bullet_loop("alienvanguard_projectile_mp", "maxix_a_stop_vanguard");
    self iPrintLn("^2[MAXIX WEAPON]^7 Vanguard Missile Gun ON!");
}

maxix_a_magic_bullet_loop(proj_name, stop_notify)
{
    self endon("disconnect");
    self endon(stop_notify);
    level endon("game_ended");
    for (;;)
    {
        self waittill("weapon_fired");
        if (!isAlive(self) || self.maxix_a_open) continue;
        eye = self getEye();
        if (!isDefined(eye)) eye = self.origin + (0, 0, 56);
        fwd = AnglesToForward(self GetPlayerAngles());
        start_pos = eye + (fwd * 32);
        end_pos = eye + (fwd * 8000);
        tr = BulletTrace(start_pos, end_pos, true, self);
        dest = end_pos;
        if (isDefined(tr) && isDefined(tr["position"])) dest = tr["position"];
        MagicBullet(proj_name, start_pos, dest, self);
    }
}

maxix_a_pull_aliens_aim()
{
    aliens = self maxix_a_get_live_aliens();
    eye = self getEye();
    if (!isDefined(eye)) eye = self.origin + (0, 0, 56);
    fwd = AnglesToForward(self GetPlayerAngles());
    tr = BulletTrace(eye, eye + (fwd * 4000), false, self);
    dest = self.origin + (fwd * 180) + (0, 0, 12);
    if (isDefined(tr) && isDefined(tr["position"])) dest = tr["position"] + (0, 0, 14);
    for (i = 0; i < aliens.size; i++)
    {
        aliens[i] SetOrigin(dest + ((i % 3) * 28, int(i / 3) * 28, 0));
        aliens[i].maxix_a_lock_pos = aliens[i].origin;
    }
    self iPrintLn("^2[MAXIX CRYPTIDS]^7 Pulled " + aliens.size + " Cryptids to crosshair!");
}

maxix_a_add_score(amount)
{
    if (!isDefined(self.score)) self.score = 0;
    self.score += amount;
    if (isDefined(self.pers) && isDefined(self.pers["score"])) self.pers["score"] += amount;
    self iPrintLn("^2[MAXIX EXTINCTION]^7 +" + amount + " Score added!");
}

/* --------------------- DRILL & HIVE CONTROL ---------------------------- */

maxix_a_toggle_god_drill()
{
    if (self.maxix_a_god_drill)
    {
        self.maxix_a_god_drill = false;
        self notify("maxix_a_stop_drill");
        self iPrintLn("^2[MAXIX DRILL]^7 Invincible Drill OFF.");
        return;
    }
    self.maxix_a_god_drill = true;
    self thread maxix_a_god_drill_loop();
    self iPrintLn("^2[MAXIX DRILL]^7 Invincible Drill ON!");
}

maxix_a_god_drill_loop()
{
    self endon("disconnect");
    self endon("maxix_a_stop_drill");
    level endon("game_ended");
    for (;;)
    {
        if (isDefined(level.drill) && isDefined(level.drill.maxhealth))
            level.drill.health = level.drill.maxhealth;
        wait 0.20;
    }
}

maxix_a_repair_drill()
{
    if (!isDefined(level.drill) || !isDefined(level.drill.maxhealth))
    {
        self iPrintLn("^3[MAXIX DRILL]^7 Drill is not active right now.");
        return;
    }
    level.drill.health = level.drill.maxhealth;
    self iPrintLn("^2[MAXIX DRILL]^7 Drill repaired to 100%!");
}

maxix_a_tp_to_drill()
{
    if (!isDefined(level.drill) || !isDefined(level.drill.origin))
    {
        self iPrintLn("^3[MAXIX DRILL]^7 Drill origin unavailable.");
        return;
    }
    self SetOrigin(level.drill.origin + (45, 0, 12));
    self SetVelocity((0, 0, 0));
    self iPrintLn("^2[MAXIX DRILL]^7 Teleported to Drill!");
}

maxix_a_print_drill_info()
{
    if (!isDefined(level.drill)) { self iPrintLn("^3[MAXIX DRILL]^7 No drill spawned."); return; }
    st = "unknown";
    if (isDefined(level.drill.state)) st = level.drill.state;
    hp = 0;
    if (isDefined(level.drill.health)) hp = level.drill.health;
    self iPrintLn("^2[MAXIX DRILL]^7 State: " + st + " | Raw Health: " + hp);
}

maxix_a_print_hive_info()
{
    destroyed = 0;
    if (isDefined(level.num_hive_destroyed)) destroyed = level.num_hive_destroyed;
    cur = "none";
    if (isDefined(level.current_hive_name)) cur = level.current_hive_name;
    self iPrintLn("^2[MAXIX HIVE]^7 Hives Destroyed: " + destroyed + " | Current Hive: " + cur);
}

maxix_a_disable_drill_mods()
{
    if (self.maxix_a_god_drill) self maxix_a_toggle_god_drill();
}

/* --------------------- CRYPTIDS (ALIENS) CONTROL ----------------------- */

maxix_a_get_live_aliens()
{
    out = [];
    if (isDefined(level.agentArray))
    {
        for (i = 0; i < level.agentArray.size; i++)
        {
            ag = level.agentArray[i];
            if (isDefined(ag) && isDefined(ag.isActive) && ag.isActive && isAlive(ag))
                out[out.size] = ag;
        }
    }
    return out;
}

maxix_a_clear_esp()
{
    aliens = self maxix_a_get_live_aliens();
    for (i = 0; i < aliens.size; i++)
        aliens[i] HudOutlineDisableForClient(self);
}

maxix_a_toggle_esp()
{
    if (self.maxix_a_esp)
    {
        self.maxix_a_esp = false;
        self notify("maxix_a_stop_esp");
        self maxix_a_clear_esp();
        self iPrintLn("^2[MAXIX CRYPTIDS]^7 Oracle Alien ESP OFF.");
        return;
    }
    self.maxix_a_esp = true;
    self thread maxix_a_esp_loop();
    self iPrintLn("^2[MAXIX CRYPTIDS]^7 Oracle Alien ESP ON!");
}

maxix_a_cycle_esp_color()
{
    if (self.maxix_a_esp_color == 2) { self.maxix_a_esp_color = 1; n = "Red"; }
    else if (self.maxix_a_esp_color == 1) { self.maxix_a_esp_color = 3; n = "Cyan"; }
    else if (self.maxix_a_esp_color == 3) { self.maxix_a_esp_color = 4; n = "Orange"; }
    else if (self.maxix_a_esp_color == 4) { self.maxix_a_esp_color = 5; n = "Yellow"; }
    else { self.maxix_a_esp_color = 2; n = "Bio-Green"; }
    self iPrintLn("^2[MAXIX CRYPTIDS]^7 Alien ESP color: " + n);
}

maxix_a_esp_loop()
{
    self endon("disconnect");
    self endon("maxix_a_stop_esp");
    level endon("game_ended");
    for (;;)
    {
        aliens = self maxix_a_get_live_aliens();
        for (i = 0; i < aliens.size; i++)
            aliens[i] HudOutlineEnableForClient(self, self.maxix_a_esp_color, false);
        wait 0.35;
    }
}

maxix_a_toggle_killaura()
{
    if (self.maxix_a_killaura)
    {
        self.maxix_a_killaura = false;
        self notify("maxix_a_stop_aura");
        self iPrintLn("^2[MAXIX CRYPTIDS]^7 Kill Aura OFF.");
        return;
    }
    self.maxix_a_killaura = true;
    self thread maxix_a_killaura_loop();
    self iPrintLn("^2[MAXIX CRYPTIDS]^7 Kill Aura ON (220u around you & drill)!");
}

maxix_a_killaura_loop()
{
    self endon("disconnect");
    self endon("maxix_a_stop_aura");
    level endon("game_ended");
    for (;;)
    {
        if (isAlive(self))
        {
            aliens = self maxix_a_get_live_aliens();
            for (i = 0; i < aliens.size; i++)
            {
                ag = aliens[i];
                if (!isDefined(ag) || !isAlive(ag) || !isDefined(ag.origin)) continue;
                near_me = (Distance(self.origin, ag.origin) <= 220);
                near_drill = (isDefined(level.drill) && isDefined(level.drill.origin) && Distance(level.drill.origin, ag.origin) <= 180);
                if (near_me || near_drill)
                    ag DoDamage(99999, ag.origin, self, self);
            }
        }
        wait 0.20;
    }
}

maxix_a_kill_all_aliens()
{
    aliens = self maxix_a_get_live_aliens();
    for (i = 0; i < aliens.size; i++)
        aliens[i] DoDamage(999999, aliens[i].origin, self, self);
    self iPrintLn("^2[MAXIX CRYPTIDS]^7 Eliminated " + aliens.size + " Cryptids!");
}

maxix_a_toggle_freeze_aliens()
{
    if (self.maxix_a_aliens_frozen)
    {
        self.maxix_a_aliens_frozen = false;
        self notify("maxix_a_stop_freeze");
        self iPrintLn("^2[MAXIX CRYPTIDS]^7 Aliens unfrozen.");
        return;
    }
    self.maxix_a_aliens_frozen = true;
    self thread maxix_a_freeze_aliens_loop();
    self iPrintLn("^2[MAXIX CRYPTIDS]^7 All active Aliens frozen!");
}

maxix_a_freeze_aliens_loop()
{
    self endon("disconnect");
    self endon("maxix_a_stop_freeze");
    level endon("game_ended");
    for (;;)
    {
        aliens = self maxix_a_get_live_aliens();
        for (i = 0; i < aliens.size; i++)
        {
            ag = aliens[i];
            if (!isDefined(ag.maxix_a_lock_pos)) ag.maxix_a_lock_pos = ag.origin;
            ag SetOrigin(ag.maxix_a_lock_pos);
        }
        wait 0.05;
    }
}

maxix_a_tp_aliens_front()
{
    aliens = self maxix_a_get_live_aliens();
    fwd = AnglesToForward(self GetPlayerAngles());
    dest = self.origin + (fwd * 150) + (0, 0, 12);
    for (i = 0; i < aliens.size; i++)
    {
        aliens[i] SetOrigin(dest + ((i % 3) * 32, int(i / 3) * 32, 0));
        aliens[i].maxix_a_lock_pos = aliens[i].origin;
    }
    self iPrintLn("^2[MAXIX CRYPTIDS]^7 Teleported " + aliens.size + " Cryptids in front of you!");
}

maxix_a_toggle_oneshot()
{
    if (self.maxix_a_oneshot)
    {
        self.maxix_a_oneshot = false;
        self notify("maxix_a_stop_oneshot");
        self iPrintLn("^2[MAXIX CRYPTIDS]^7 One-Shot Kill Aliens OFF.");
        return;
    }
    self.maxix_a_oneshot = true;
    self thread maxix_a_oneshot_loop();
    self iPrintLn("^2[MAXIX CRYPTIDS]^7 One-Shot Kill Aliens ON!");
}

maxix_a_oneshot_loop()
{
    self endon("disconnect");
    self endon("maxix_a_stop_oneshot");
    level endon("game_ended");
    for (;;)
    {
        aliens = self maxix_a_get_live_aliens();
        for (i = 0; i < aliens.size; i++)
        {
            if (isDefined(aliens[i].health) && aliens[i].health > 1)
                aliens[i].health = 1;
        }
        wait 0.25;
    }
}

maxix_a_count_aliens()
{
    aliens = self maxix_a_get_live_aliens();
    self iPrintLn("^2[MAXIX CRYPTIDS]^7 Active Cryptids: " + aliens.size);
}

maxix_a_disable_cryptid_mods()
{
    if (self.maxix_a_esp) self maxix_a_toggle_esp();
    if (self.maxix_a_killaura) self maxix_a_toggle_killaura();
    if (self.maxix_a_aliens_frozen) self maxix_a_toggle_freeze_aliens();
    if (self.maxix_a_oneshot) self maxix_a_toggle_oneshot();
}

/* --------------------- MOVEMENT & PERKS -------------------------------- */

maxix_a_toggle_noclip()
{
    if (!self.maxix_a_noclip && self.maxix_a_ufo) self maxix_a_toggle_ufo();
    SetDvar("sv_cheats", 1); wait 0.05; executecommand("noclip"); wait 0.10;
    self.maxix_a_noclip = !self.maxix_a_noclip;
}

maxix_a_toggle_ufo()
{
    if (!self.maxix_a_ufo && self.maxix_a_noclip) self maxix_a_toggle_noclip();
    SetDvar("sv_cheats", 1); wait 0.05; executecommand("ufo"); wait 0.10;
    self.maxix_a_ufo = !self.maxix_a_ufo;
}

maxix_a_toggle_jetpack()
{
    if (self.maxix_a_jetpack) { self.maxix_a_jetpack = false; self notify("maxix_a_stop_jp"); return; }
    self.maxix_a_jetpack = true;
    SetDvar("jump_enableFallDamage", 0);
    self thread maxix_a_jetpack_loop();
    self iPrintLn("^2[MAXIX ALIEN]^7 Exo Jetpack ON! Hold JUMP in air.");
}

maxix_a_jetpack_loop()
{
    self endon("disconnect");
    self endon("maxix_a_stop_jp");
    level endon("game_ended");
    for (;;)
    {
        if (self.maxix_a_jetpack && isAlive(self) && !self.maxix_a_open && self JumpButtonPressed() && !self IsOnGround())
        {
            v = self GetVelocity();
            if (!isDefined(v)) v = (0, 0, 0);
            z = v[2] + 65; if (z > 360) z = 360;
            self SetVelocity((v[0], v[1], z));
        }
        wait 0.05;
    }
}

maxix_a_toggle_multijump()
{
    if (self.maxix_a_multijump) { self.maxix_a_multijump = false; self notify("maxix_a_stop_mj"); return; }
    self.maxix_a_multijump = true;
    SetDvar("jump_enableFallDamage", 0);
    self thread maxix_a_multijump_loop();
    self iPrintLn("^2[MAXIX ALIEN]^7 Multi-Jump ON!");
}

maxix_a_multijump_loop()
{
    self endon("disconnect");
    self endon("maxix_a_stop_mj");
    level endon("game_ended");
    was_p = false;
    for (;;)
    {
        if (self.maxix_a_multijump && isAlive(self) && !self.maxix_a_open)
        {
            pr = self JumpButtonPressed();
            if (pr && !was_p && !self IsOnGround())
            {
                v = self GetVelocity(); if (!isDefined(v)) v = (0, 0, 0);
                self SetVelocity((v[0], v[1], 310));
            }
            was_p = pr;
        }
        else was_p = false;
        wait 0.05;
    }
}

maxix_a_toggle_moon()
{
    self.maxix_a_moon = !self.maxix_a_moon;
    if (self.maxix_a_moon)
    {
        SetDvar("g_gravity", 220);
        SetDvar("jump_height", 150);
        SetDvar("jump_enableFallDamage", 0);
        self iPrintLn("^2[MAXIX ALIEN]^7 Moon Gravity Mode ON!");
    }
    else
    {
        if (isDefined(self.maxix_a_orig_gravity) && self.maxix_a_orig_gravity != "") SetDvar("g_gravity", self.maxix_a_orig_gravity);
        if (isDefined(self.maxix_a_orig_jump) && self.maxix_a_orig_jump != "") SetDvar("jump_height", self.maxix_a_orig_jump);
        if (isDefined(self.maxix_a_orig_fall) && self.maxix_a_orig_fall != "") SetDvar("jump_enableFallDamage", self.maxix_a_orig_fall);
        self iPrintLn("^2[MAXIX ALIEN]^7 Moon Gravity Mode OFF.");
    }
}

maxix_a_restore_movement()
{
    if (self.maxix_a_noclip) self maxix_a_toggle_noclip();
    if (self.maxix_a_ufo) self maxix_a_toggle_ufo();
    if (self.maxix_a_jetpack) self maxix_a_toggle_jetpack();
    if (self.maxix_a_multijump) self maxix_a_toggle_multijump();
    if (self.maxix_a_moon) self maxix_a_toggle_moon();
    self.moveSpeedScaler = 1.0;
    self maps\mp\gametypes\_weapons::updateMoveSpeedScale();
    if (isDefined(self.maxix_a_orig_jump) && self.maxix_a_orig_jump != "") SetDvar("jump_height", self.maxix_a_orig_jump);
    self iPrintLn("^2[MAXIX ALIEN]^7 Movement restored.");
}

maxix_a_give_all_perks()
{
    perks = ["specialty_fastreload", "specialty_quickdraw", "specialty_lightweight", "specialty_marathon", "specialty_stalker", "specialty_fastsprintrecovery", "specialty_quickswap", "specialty_regenfaster", "specialty_bulletaccuracy", "specialty_extraammo", "specialty_sharp_focus", "specialty_falldamage", "specialty_scavenger", "specialty_fastoffhand"];
    for (i = 0; i < perks.size; i++)
    {
        self givePerk(perks[i], false);
        self.maxix_a_perks[perks[i]] = true;
    }
    self iPrintLn("^2[MAXIX ALIEN]^7 All 14 Extinction perks granted!");
}

maxix_a_clear_perks()
{
    foreach (pk, on in self.maxix_a_perks)
    {
        if (on) { self _unsetPerk(pk); self.maxix_a_perks[pk] = false; }
    }
    self iPrintLn("^2[MAXIX ALIEN]^7 MAXIX perks cleared.");
}

/* --------------------- CO-OP PLAYERS / VISUALS / PROGRESSION ----------- */

maxix_a_build_player_list()
{
    items = [];
    self.maxix_a_player_list = [];
    if (isDefined(level.players))
    {
        for (i = 0; i < level.players.size; i++)
        {
            p = level.players[i];
            if (!isDefined(p) || !isPlayer(p)) continue;
            self.maxix_a_player_list[self.maxix_a_player_list.size] = p;
            nm = "Player " + (i + 1);
            if (isDefined(p.name)) nm = p.name;
            if (p == self) nm = nm + " (HOST)";
            items[items.size] = maxix_a_clip_label(nm, 22);
        }
    }
    items[items.size] = "BACK";
    return items;
}

maxix_a_all_players_action(act)
{
    if (!isDefined(level.players)) return;
    cnt = 0;
    for (i = 0; i < level.players.size; i++)
    {
        p = level.players[i];
        if (!isDefined(p) || !isPlayer(p)) continue;
        if (act == "heal" && isAlive(p) && isDefined(p.maxhealth)) p.health = p.maxhealth;
        else if (act == "cash") p maps\mp\alien\_persistence::give_player_currency(5000, undefined, undefined, true);
        else if (act == "points") p maps\mp\alien\_persistence::give_player_points(5);
        else if (act == "upgrades") self maxix_a_max_all_upgrades(p);
        else if (act == "god" && isAlive(p)) { p.maxhealth = 99999; p.health = 99999; }
        else if (act == "tp" && p != self && isAlive(p)) p SetOrigin(self.origin + (40, 0, 10));
        cnt++;
    }
    self iPrintLn("^2[MAXIX CO-OP]^7 Action '" + act + "' applied to " + cnt + " players!");
}

maxix_a_list_players()
{
    if (!isDefined(level.players)) return;
    for (i = 0; i < level.players.size; i++)
    {
        if (isDefined(level.players[i]) && isDefined(level.players[i].name))
            self iPrintLn("^2" + (i + 1) + ".^7 " + level.players[i].name);
    }
}

maxix_a_restore_visuals()
{
    SetDvar("camera_thirdPerson", self.maxix_a_orig_third);
    SetDvar("cg_drawGun", self.maxix_a_orig_gun);
    SetDvar("cg_fov", self.maxix_a_orig_fov);
    SetDvar("r_fullbright", 0);
    SetDvar("cg_laserForceOn", 0);
    if (self.maxix_a_thermal) { self ThermalVisionOff(); self.maxix_a_thermal = false; }
    self iPrintLn("^2[MAXIX ALIEN]^7 Visuals restored.");
}

maxix_a_set_alien_prestige(val)
{
    if (val < 0) val = 0;
    if (val > 25) val = 25;
    self maps\mp\alien\_persistence::set_player_prestige(val);
    executecommand("setPlayerDataInt alienPlayerStats prestige " + val);
    executecommand("uploadStats");
    self iPrintLn("^2[MAXIX EXTINCTION]^7 Extinction Prestige saved: " + val);
}

maxix_a_set_alien_rank(val)
{
    if (val < 1) val = 1;
    if (val > 31) val = 31;
    self maps\mp\alien\_persistence::set_player_rank(val);
    if (val == 31)
    {
        self maps\mp\alien\_persistence::set_player_xp(1845000);
        executecommand("setPlayerDataInt alienPlayerStats experience 1845000");
    }
    executecommand("setPlayerDataInt alienPlayerStats rank " + val);
    executecommand("uploadStats");
    self iPrintLn("^2[MAXIX EXTINCTION]^7 Extinction Rank saved: " + val);
}

maxix_a_safe_restart(cmd)
{
    self.maxix_a_open = false;
    self maxix_a_destroy_welcome();
    self maxix_a_destroy_hud();
    if (isDefined(level.maxix_a_anchor))
    {
        level.maxix_a_anchor clearAllTextAfterHudElem();
        level.maxix_a_anchor destroyElem();
        level.maxix_a_anchor = undefined;
    }
    level.maxix_a_strings = [];
    wait 0.10;
    executecommand(cmd);
}

maxix_a_refresh_hud()
{
    was_open = self.maxix_a_open;
    sp = self.maxix_a_page;
    sc = self.maxix_a_cursor;
    self maxix_a_destroy_hud();
    if (isDefined(level.maxix_a_anchor))
    {
        level.maxix_a_anchor clearAllTextAfterHudElem();
        level.maxix_a_strings = [];
    }
    self maxix_a_create_hud();
    self.maxix_a_page = sp;
    self.maxix_a_cursor = sc;
    self.maxix_a_open = was_open;
    if (was_open) { self maxix_a_set_visible(true); self maxix_a_draw_menu(false); }
    self iPrintLn("^2[MAXIX ALIEN]^7 HUD refreshed!");
}

maxix_a_restore_all()
{
    self maxix_a_restore_self();
    self maxix_a_disable_aimbot();
    if (self.maxix_a_inf_cash) self maxix_a_toggle_inf_cash();
    self maxix_a_disable_weapon_mods();
    self maxix_a_disable_drill_mods();
    self maxix_a_disable_cryptid_mods();
    self maxix_a_restore_movement();
    self maxix_a_clear_perks();
    self maxix_a_restore_visuals();
    SetSlowMotion(1.0, 1.0, 0.25);
    SetDvar("timescale", 1.0);
    self iPrintLn("^2[MAXIX ALIEN]^7 All modifications restored.");
}

/* --------------------- THEMES & LANGUAGE (EN/FR) ----------------------- */

maxix_a_apply_theme(theme_name, silent)
{
    if (!isDefined(silent)) silent = false;
    self.maxix_a_rainbow = false;
    self.maxix_a_rainbow_loop = false;
    self notify("maxix_a_stop_rb");
    self.maxix_a_theme = theme_name;

    if (theme_name == "cryptid") c = (0.68, 0.22, 1.00);
    else if (theme_name == "venom") c = (0.04, 0.88, 0.96);
    else if (theme_name == "crimson") c = (0.96, 0.14, 0.22);
    else if (theme_name == "plasma") c = (1.00, 0.80, 0.12);
    else if (theme_name == "orange") c = (1.00, 0.55, 0.08);
    else if (theme_name == "ghost") c = (0.88, 0.96, 1.00);
    else c = (0.12, 0.96, 0.36);

    if (isDefined(self.maxix_a_topline)) self.maxix_a_topline.color = c;
    if (isDefined(self.maxix_a_divider)) self.maxix_a_divider.color = c;
    if (isDefined(self.maxix_a_footline)) self.maxix_a_footline.color = c;
    if (isDefined(self.maxix_a_hl)) self.maxix_a_hl.color = c;
    if (isDefined(self.maxix_a_nav_title)) self.maxix_a_nav_title.color = c;
    if (isDefined(self.maxix_a_opt_title)) self.maxix_a_opt_title.color = c;

    if (!silent)
    {
        self maxix_a_save_persistent_prefs();
        self iPrintLn("^2[MAXIX THEME]^7 Alien theme permanently saved: " + theme_name);
    }
}

maxix_a_toggle_rainbow(enabled, silent)
{
    if (!isDefined(silent)) silent = false;
    if (enabled)
    {
        self.maxix_a_rainbow = true;
        if (!self.maxix_a_rainbow_loop)
        {
            self.maxix_a_rainbow_loop = true;
            self thread maxix_a_rainbow_pulse();
        }
        if (!silent) self maxix_a_save_persistent_prefs();
    }
    else
    {
        self.maxix_a_rainbow = false;
        self.maxix_a_rainbow_loop = false;
        self notify("maxix_a_stop_rb");
        self maxix_a_apply_theme(self.maxix_a_theme, true);
        if (!silent) self maxix_a_save_persistent_prefs();
    }
}

maxix_a_rainbow_pulse()
{
    self endon("disconnect");
    self endon("maxix_a_stop_rb");
    level endon("game_ended");
    cols = [(0.12, 0.96, 0.36), (0.04, 0.88, 0.96), (0.68, 0.22, 1.00), (0.96, 0.14, 0.38), (1.00, 0.80, 0.12)];
    ci = 0;
    for (;;)
    {
        c = cols[ci];
        if (isDefined(self.maxix_a_topline)) self.maxix_a_topline.color = c;
        if (isDefined(self.maxix_a_divider)) self.maxix_a_divider.color = c;
        if (isDefined(self.maxix_a_footline)) self.maxix_a_footline.color = c;
        if (isDefined(self.maxix_a_hl)) self.maxix_a_hl.color = c;
        if (isDefined(self.maxix_a_nav_title)) self.maxix_a_nav_title.color = c;
        if (isDefined(self.maxix_a_opt_title)) self.maxix_a_opt_title.color = c;
        ci++; if (ci >= cols.size) ci = 0;
        wait 0.14;
    }
}

maxix_a_set_language(lang)
{
    if (!isDefined(lang) || (lang != "fr" && lang != "en")) lang = "en";
    self.maxix_a_lang = lang;
    self maxix_a_save_persistent_prefs();

    if (lang == "fr")
    {
        self.maxix_a_nav_title_str = "^2SECTEURS";
        self.maxix_a_opt_title_str = "^2SYSTEMES ALIEN";
        self.maxix_a_controls_str = "^2VISER^7 HAUT  ^2|^7  ^2TIR^7 BAS  ^2|^7  ^2UTILISER^7 OK  ^2|^7  ^2MELEE^7 RETOUR";
    }
    else
    {
        self.maxix_a_nav_title_str = "^2SECTORS";
        self.maxix_a_opt_title_str = "^2ALIEN SYSTEMS";
        self.maxix_a_controls_str = "^2ADS^7 UP  ^2|^7  ^2FIRE^7 DOWN  ^2|^7  ^2USE^7 OK  ^2|^7  ^2MELEE^7 BACK";
    }

    if (isDefined(self.maxix_a_nav_title)) self maxix_a_safe_text(self.maxix_a_nav_title, self.maxix_a_nav_title_str);
    if (isDefined(self.maxix_a_opt_title)) self maxix_a_safe_text(self.maxix_a_opt_title, self.maxix_a_opt_title_str);
    if (isDefined(self.maxix_a_controls)) self maxix_a_safe_text(self.maxix_a_controls, self.maxix_a_controls_str);

    self.maxix_a_last_nav = undefined;
    self.maxix_a_last_opt = undefined;
    self.maxix_a_last_status = undefined;
    self maxix_a_draw_menu(false);

    if (lang == "fr")
        self iPrintLn("^2[MAXIX LANGUE]^7 Francais sauvegarde DEFINITIVEMENT (MP + Alien) !");
    else
        self iPrintLn("^2[MAXIX LANGUAGE]^7 English permanently saved (MP + Alien)!");
}

maxix_a_tr(text)
{
    if (!isDefined(text) || text == "") return "";
    if (!isDefined(self.maxix_a_lang) || self.maxix_a_lang != "fr") return text;
    self maxix_a_ensure_fr();
    if (isDefined(level.maxix_a_fr[text])) return level.maxix_a_fr[text];
    return text;
}

maxix_a_ensure_fr()
{
    if (isDefined(level.maxix_a_fr)) return;
    level.maxix_a_fr = [];

    // Categories (all <= 10 chars -> NEVER overflow sidebar!)
    level.maxix_a_fr["SELF"] = "SOI-MEME";
    level.maxix_a_fr["AIMBOT"] = "AIMBOT";
    level.maxix_a_fr["ECONOMY"] = "ECONOMIE";
    level.maxix_a_fr["WEAPONS"] = "ARMES";
    level.maxix_a_fr["DRILL"] = "FOREUSE";
    level.maxix_a_fr["CRYPTIDS"] = "CRYPTIDES";
    level.maxix_a_fr["MOVEMENT"] = "MOUVEMENT";
    level.maxix_a_fr["PERKS"] = "ATOUTS";
    level.maxix_a_fr["PLAYERS"] = "JOUEURS";
    level.maxix_a_fr["VISUALS"] = "VISUELS";
    level.maxix_a_fr["EXTINCTION"] = "EXTINCTION";
    level.maxix_a_fr["THEMES"] = "THEMES";
    level.maxix_a_fr["LANGUAGE"] = "LANGUE";

    // Statuses & Nav
    level.maxix_a_fr["STATUS: ON"] = "STATUT: ACTIF";
    level.maxix_a_fr["STATUS: OFF"] = "STATUT: INACTIF";
    level.maxix_a_fr["STATUS: ACTIVE"] = "STATUT: ACTIF";
    level.maxix_a_fr["STATUS: INACTIVE"] = "STATUT: INACTIF";
    level.maxix_a_fr["STATUS: READY"] = "STATUT: PRET";
    level.maxix_a_fr["STATUS: CUSTOM"] = "STATUT: PERSO";
    level.maxix_a_fr["BACK"] = "RETOUR";
    level.maxix_a_fr["< PREV PAGE"] = "< PAGE PREC.";
    level.maxix_a_fr["NEXT PAGE >"] = "PAGE SUIV. >";
    level.maxix_a_fr["REFRESH LIST"] = "ACTUALISER";

    // Self (all crisp <= 20 chars -> <= 190 chars total)
    level.maxix_a_fr["SUPER SOLDIER (ALL)"] = "SUPER SOLDAT (TOUT)";
    level.maxix_a_fr["God Mode"] = "Mode Dieu";
    level.maxix_a_fr["Auto Heal"] = "Soin Auto";
    level.maxix_a_fr["Auto Self-Revive"] = "Auto-Reanim. Auto";
    level.maxix_a_fr["No Fall Damage"] = "Sans Degats Chute";
    level.maxix_a_fr["Invisibility"] = "Invisibilite";
    level.maxix_a_fr["No Target (Aliens)"] = "Invisible Aliens";
    level.maxix_a_fr["+5 Self-Revives"] = "+5 Auto-Reanim.";
    level.maxix_a_fr["Revive ALL Downed"] = "Reanimer TOUS";
    level.maxix_a_fr["Heal / Boost 300 HP"] = "Soin / 300 PV";
    level.maxix_a_fr["Restore Self"] = "Restaurer Soi";

    // Aimbot (<= 160 chars total -> 100% visible in IW6!)
    level.maxix_a_fr["Toggle Aimbot"] = "Activer Aimbot";
    level.maxix_a_fr["Style: Legit"] = "Style: Legit";
    level.maxix_a_fr["Style: Smooth"] = "Style: Fluide";
    level.maxix_a_fr["Style: Snap"] = "Style: Snap";
    level.maxix_a_fr["Style: Rage Auto"] = "Style: Rage Auto";
    level.maxix_a_fr["Style: Silent Kill"] = "Style: Silent Kill";
    level.maxix_a_fr["AIMBOT SETTINGS >"] = "REGLAGES AIMBOT >";
    level.maxix_a_fr["Aim Assist Toggle"] = "Aide Visee On/Off";
    level.maxix_a_fr["Disable Aimbot"] = "Couper Aimbot";
    level.maxix_a_fr["Aim Part (Head/Body)"] = "Zone (Tete/Corps)";
    level.maxix_a_fr["Activation (ADS/All)"] = "Mode (Viser/Tout)";
    level.maxix_a_fr["Cycle FOV (35-180)"] = "FOV (35-180 deg)";
    level.maxix_a_fr["Wall Visibility"] = "Verif. Murs";

    // Economy
    level.maxix_a_fr["Give $1,000 Cash"] = "Donner 1 000$";
    level.maxix_a_fr["Give $5,000 Cash"] = "Donner 5 000$";
    level.maxix_a_fr["Max Cash ($60,000)"] = "Argent Max 60000$";
    level.maxix_a_fr["Infinite Cash Loop"] = "Argent Infini";
    level.maxix_a_fr["+1 Skill Point"] = "+1 Pt Competence";
    level.maxix_a_fr["+5 Skill Points"] = "+5 Pts Competence";
    level.maxix_a_fr["Max Skill Pts (50)"] = "50 Pts Competence";
    level.maxix_a_fr["Max 6 Upgrades Lvl4"] = "Max 6 Amel. Niv 4";
    level.maxix_a_fr["+50 Teeth (Tokens)"] = "+50 Dents Alien";
    level.maxix_a_fr["5000 Teeth & Armory"] = "5000 Dents + Arm.";

    // Weapons + Heavy
    level.maxix_a_fr["Infinite Ammo"] = "Munitions Infinies";
    level.maxix_a_fr["Bottomless Clip"] = "Chargeur Infini";
    level.maxix_a_fr["Explosive Bullets"] = "Balles Explosives";
    level.maxix_a_fr["Teleport Gun"] = "Pistolet TP";
    level.maxix_a_fr["No Recoil & Spread"] = "Zero Recul/Disp.";
    level.maxix_a_fr["Super Melee Range"] = "Super Portee Melee";
    level.maxix_a_fr["Refill All Ammo"] = "Recharger Armes";
    level.maxix_a_fr["ALIEN ARMORY >"] = "ARMURERIE ALIEN >";
    level.maxix_a_fr["HEAVY & VENOM-X >"] = "LOURDES & VENOM >";
    level.maxix_a_fr["Drop Current Weapon"] = "Lacher Arme";
    level.maxix_a_fr["Disable Weapon Mods"] = "Couper Mods Armes";
    level.maxix_a_fr["Minigun (Lvl 4)"] = "Minigun (Niv 4)";
    level.maxix_a_fr["MK32 Launcher (Lvl4)"] = "MK32 (Niv 4)";
    level.maxix_a_fr["MAAWS Launcher"] = "Lance-Roq. MAAWS";
    level.maxix_a_fr["Panzerfaust 3"] = "Panzerfaust 3";
    level.maxix_a_fr["Venom-X (Base)"] = "Venom-X (Base)";
    level.maxix_a_fr["Venom-X (Fire)"] = "Venom-X (Feu)";
    level.maxix_a_fr["Venom-X (Lightning)"] = "Venom-X (Foudre)";
    level.maxix_a_fr["Venom-X (Stun)"] = "Venom-X (Choc)";

    // Drill & Hive
    level.maxix_a_fr["Invincible Drill"] = "Foreuse Invincible";
    level.maxix_a_fr["Repair Drill 100%"] = "Reparer Foreuse";
    level.maxix_a_fr["Teleport To Drill"] = "TP vers Foreuse";
    level.maxix_a_fr["Print Drill Health"] = "Info Sante Foreuse";
    level.maxix_a_fr["Print Hive Progress"] = "Info Ruches";
    level.maxix_a_fr["Disable Drill Mods"] = "Couper Mods For.";

    // Cryptids
    level.maxix_a_fr["Oracle Alien ESP"] = "Wallhack ESP";
    level.maxix_a_fr["Cycle ESP Color"] = "Couleur ESP";
    level.maxix_a_fr["Kill Aura (220u)"] = "Aura Mortelle";
    level.maxix_a_fr["Kill All Aliens"] = "Tuer Tous Aliens";
    level.maxix_a_fr["Freeze Aliens"] = "Geler Aliens";
    level.maxix_a_fr["TP Aliens In Front"] = "TP Aliens Devant";
    level.maxix_a_fr["One-Shot Aliens"] = "Aliens 1-Tir";
    level.maxix_a_fr["Count Active Aliens"] = "Compter Aliens";
    level.maxix_a_fr["Disable Cryptid Mods"] = "Couper Mods Cryp.";

    // Movement
    level.maxix_a_fr["Toggle Noclip"] = "Noclip (On/Off)";
    level.maxix_a_fr["Toggle UFO Fly"] = "Vol UFO (On/Off)";
    level.maxix_a_fr["Exo Jetpack"] = "Jetpack Exo";
    level.maxix_a_fr["Multi-Jump"] = "Multi-Saut";
    level.maxix_a_fr["Moon Gravity"] = "Gravite Lunaire";
    level.maxix_a_fr["Super Jump 120"] = "Super Saut 120";
    level.maxix_a_fr["Speed x1.5"] = "Vitesse x1.5";
    level.maxix_a_fr["Speed x2.0"] = "Vitesse x2.0";
    level.maxix_a_fr["Save Position"] = "Sauver Position";
    level.maxix_a_fr["Return Position"] = "Retour Position";
    level.maxix_a_fr["Restore Movement"] = "Restaurer Mouv.";

    // Perks
    level.maxix_a_fr["Give All 14 Perks"] = "Donner 14 Atouts";
    level.maxix_a_fr["Fast Reload"] = "Passe-Passe";
    level.maxix_a_fr["Quickdraw"] = "Bonne Gachette";
    level.maxix_a_fr["Lightweight"] = "Poids Leger";
    level.maxix_a_fr["Marathon"] = "Marathon";
    level.maxix_a_fr["Stalker"] = "Traqueur";
    level.maxix_a_fr["Fast Regen"] = "Regen. Rapide";
    level.maxix_a_fr["Bullet Accuracy"] = "Precision Balles";
    level.maxix_a_fr["Clear MAXIX Perks"] = "Retirer Atouts";

    // Players
    level.maxix_a_fr["SELECT PLAYER >"] = "CHOISIR JOUEUR >";
    level.maxix_a_fr["Heal ALL Players"] = "Soigner TOUS";
    level.maxix_a_fr["Give $5,000 To ALL"] = "5000$ a TOUS";
    level.maxix_a_fr["+5 Skill Pts To ALL"] = "+5 Pts a TOUS";
    level.maxix_a_fr["Max Upgrades ALL"] = "Max Amel. TOUS";
    level.maxix_a_fr["God Mode ALL"] = "Mode Dieu TOUS";
    level.maxix_a_fr["Teleport ALL To Me"] = "TP TOUS sur Moi";
    level.maxix_a_fr["List Players"] = "Lister Joueurs";
    level.maxix_a_fr["Heal / Revive Target"] = "Soigner/Reanimer";
    level.maxix_a_fr["Give $10,000 Cash"] = "Donner 10 000$";
    level.maxix_a_fr["+10 Skill Points"] = "+10 Pts Comp.";
    level.maxix_a_fr["Max 6 Upgrades"] = "Max 6 Amelior.";
    level.maxix_a_fr["Give God Mode"] = "Donner Mode Dieu";
    level.maxix_a_fr["Teleport To Target"] = "TP vers Cible";
    level.maxix_a_fr["Summon Target To Me"] = "Amener sur Moi";

    // Visuals
    level.maxix_a_fr["Third Person"] = "3eme Personne";
    level.maxix_a_fr["Weapon Model"] = "Afficher Arme";
    level.maxix_a_fr["FOV 90"] = "FOV 90";
    level.maxix_a_fr["FOV 100"] = "FOV 100";
    level.maxix_a_fr["FOV 110 (ProMod)"] = "FOV 110 (ProMod)";
    level.maxix_a_fr["FOV 120 (Max)"] = "FOV 120 (Max)";
    level.maxix_a_fr["Fullbright Toggle"] = "Fullbright";
    level.maxix_a_fr["Laser Sight Toggle"] = "Viseur Laser";
    level.maxix_a_fr["Thermal Vision"] = "Vision Thermique";
    level.maxix_a_fr["Restore Visuals"] = "Restaurer Visuels";

    // Extinction
    level.maxix_a_fr["Unlock All Alien"] = "Tout Debloquer";
    level.maxix_a_fr["Prestige 25 (MAX)"] = "Prestige 25 MAX";
    level.maxix_a_fr["Rank 31 (MAX)"] = "Rang 31 MAX";
    level.maxix_a_fr["+100,000 Score"] = "+100 000 Score";
    level.maxix_a_fr["Rocket Gun (MAAWS)"] = "Arme Roquettes";
    level.maxix_a_fr["Vanguard Missile Gun"] = "Arme Missiles";
    level.maxix_a_fr["Pull Aliens To Aim"] = "Attirer Aliens Visee";
    level.maxix_a_fr["Slow Motion 0.50x"] = "Ralenti 0.50x";
    level.maxix_a_fr["Normal Speed 1.0x"] = "Vitesse 1.0x";
    level.maxix_a_fr["Turbo Speed 1.5x"] = "Turbo 1.5x";
    level.maxix_a_fr["Fast Restart"] = "Relance Rapide";
    level.maxix_a_fr["Full Map Restart"] = "Relance Map";
    level.maxix_a_fr["Refresh Menu HUD"] = "Rafraichir HUD";
    level.maxix_a_fr["Restore All"] = "Tout Reinit.";

    // Themes & Language
    level.maxix_a_fr["Bio-Green (Default)"] = "Bio-Vert (Defaut)";
    level.maxix_a_fr["Cryptid Purple"] = "Violet Cryptide";
    level.maxix_a_fr["Venom Cyan"] = "Cyan Venom";
    level.maxix_a_fr["Hive Crimson"] = "Rouge Ruche";
    level.maxix_a_fr["Plasma Gold"] = "Or Plasma";
    level.maxix_a_fr["Bio-Orange"] = "Orange Bio";
    level.maxix_a_fr["Ghost White"] = "Blanc Fantome";
    level.maxix_a_fr["Rainbow Bio-Pulse"] = "Bio-Pulse RGB";
    level.maxix_a_fr["English (Default)"] = "Anglais (Defaut)";
    level.maxix_a_fr["Francais (French)"] = "Francais (Actif)";
}
