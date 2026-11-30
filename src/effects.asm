; ============================================================================
; Multi-Part Manager, 1x2 & 2x2 & Reverse Scrollers, Copper, VU, Greets, Input
; ============================================================================

; --- Setup Screen Layout for current_part (0..3) ---
setup_part:
    lda #$05
    sta flash_timer
    lda #$00
    sta dirty_cnt
    sta greets_col
    sta greets_tick
    sta tunnel_half

    ; Clear Rows 7..22 (16 rows = 640 bytes: $4118..$4397) to space ($20) & Color RAM to $00
    ldx #$00
sp_clr1:
    lda #$20
    sta TEXT_SCR + 280,x
    sta TEXT_SCR + 536,x
    lda #$00
    sta COLOR_RAM + 280,x
    sta COLOR_RAM + 536,x
    inx
    bne sp_clr1

    ldx #$00
sp_clr2:
    lda #$20
    sta TEXT_SCR + 792,x
    lda #$00
    sta COLOR_RAM + 792,x
    inx
    cpx #$80
    bne sp_clr2

    lda current_part
    bne sp_chk1

    ; --- Part 0: 3D Cube + 1x2 Water Reflection ---
    ldx #$27
sp_p0:
    lda p1_hdr_txt,x
    sta ROW11,x
    lda p1_sub_txt,x
    sta ROW12,x
    lda vu_template_txt,x
    sta ROW13,x
    lda #$0F
    sta COL13,x
    dex
    bpl sp_p0
    rts

sp_chk1:
    cmp #$01
    bne sp_chk2

    ; --- Part 1: 3D Wireframe Crystal + Giant 2x2 Multicolor Scroller ---
    ldx #$27
sp_p1:
    lda p2_hdr_txt,x
    sta ROW8,x
    dex
    bpl sp_p1
    jsr clear_2x2_rows
    rts

sp_chk2:
    cmp #$02
    bne sp_part3

    ; --- Part 2: 3D Vortex Tunnel + SUNRIDER Sprites + 2x2 Scroller ---
    ldx #$27
sp_p2_hdr:
    lda p3_hdr_txt,x
    sta ROW8,x
    dex
    bpl sp_p2_hdr

    ; Pre-populate radial tunnel colors in COL9..COL17 (360 bytes)
    ldx #$00
sp_p2_col1:
    lda tunnel_col_tab,x
    sta COL9,x
    inx
    cpx #$B4
    bne sp_p2_col1

    ldx #$00
sp_p2_col2:
    lda tunnel_col_tab + 180,x
    sta COL9 + 180,x
    inx
    cpx #$B4
    bne sp_p2_col2

    ; Render both halves immediately so frame 1 of Part 2 is already full!
    lda #$01
    sta tunnel_half
    jsr render_vortex_tunnel_3d
    jsr render_vortex_tunnel_3d
    jsr clear_2x2_rows
    rts

sp_part3:
    ; --- Part 3: 3D DNA Double-Helix + Scene Greetings + 2x2 Scroller ---
    ldx #$27
sp_p3:
    lda p4_hdr_txt,x
    sta ROW11,x
    lda vu_template_txt,x
    sta ROW13,x
    lda #$0F
    sta COL13,x
    dex
    bpl sp_p3
    jsr clear_2x2_rows
    rts

clear_2x2_rows:
    ldx #$27
    lda #$20
c2r_loop:
    sta ROW19,x
    sta ROW20,x
    dex
    bpl c2r_loop
    rts

; --- Copper Raster Bar Renderer ---
render_copper_bars:
    ldx #$1F
    lda #$00
clr_cbuf:
    sta copper_buf,x
    dex
    bpl clr_cbuf

    ldx copper_t3
    lda sin_copper_3,x
    tax
    ldy #$00
draw_bar3:
    lda copper_bar3_tab,y
    beq skip_b3
    sta copper_buf,x
skip_b3:
    inx
    iny
    cpy #$0A
    bne draw_bar3

    ldx copper_t2
    lda sin_copper_2,x
    tax
    ldy #$00
draw_bar2:
    lda copper_bar2_tab,y
    beq skip_b2
    sta copper_buf,x
skip_b2:
    inx
    iny
    cpy #$0A
    bne draw_bar2

    lda theme_idx
    asl
    sta tmp0
    asl
    asl
    clc
    adc tmp0
    sta tmp1
    ldx copper_t1
    lda sin_copper_1,x
    tax
    ldy #$00
draw_bar1:
    tya
    clc
    adc tmp1
    sty tmp2
    tay
    lda copper_themes,y
    sta copper_buf,x
    ldy tmp2
    inx
    iny
    cpy #$0A
    bne draw_bar1

    inc copper_t1
    inc copper_t2
    inc copper_t2
    inc copper_t3
    lda current_part
    cmp #$03
    bne rcb_done
    inc copper_t1           ; Extra energy in Finale!
rcb_done:
    rts

; --- Part 0: 1x2 Main Scroller + Synchronized Water Reflection ---
update_main_scroll:
    lda scroll_paused
    beq ums_active
    jmp ums_done
ums_active:
    lda scroll_x
    sec
    sbc scroll_speed
    sta scroll_x
    bmi ums_need_shift
    jmp ums_reg
ums_need_shift:
    clc
    adc #$08
    sta scroll_x

    ldx #$00
ums_shift:
    lda ROW16 + 1,x
    sta ROW16,x
    lda ROW17 + 1,x
    sta ROW17,x
    lda ROW19 + 1,x
    sta ROW19,x
    lda ROW20 + 1,x
    sta ROW20,x
    inx
    cpx #$27
    bne ums_shift

ums_next_char:
    ldy #$00
    lda (scroll_ptr_lo),y
    cmp #$FF
    bne ums_not_wrap
    lda #<main_scrolltext
    sta scroll_ptr_lo
    lda #>main_scrolltext
    sta scroll_ptr_hi
    jmp ums_next_char

ums_not_wrap:
    cmp #$F1
    bne ums_not_s1
    lda #$01
    sta scroll_speed
    jmp ums_adv_ctrl
ums_not_s1:
    cmp #$F2
    bne ums_not_s2
    lda #$02
    sta scroll_speed
    jmp ums_adv_ctrl
ums_not_s2:
    cmp #$F3
    bne ums_draw_char
    lda #$03
    sta scroll_speed
ums_adv_ctrl:
    inc scroll_ptr_lo
    bne ums_next_char
    inc scroll_ptr_hi
    jmp ums_next_char

ums_draw_char:
    and #$3F
    sta ROW16 + 39
    ora #$40
    sta ROW17 + 39
    and #$3F
    ora #$80
    sta ROW19 + 39
    and #$3F
    ora #$C0
    sta ROW20 + 39

    inc scroll_ptr_lo
    bne ums_reg
    inc scroll_ptr_hi

ums_reg:
    lda scroll_x
    and #$07
    ora #$C0
    sta scroll_x_reg
ums_done:
    rts

; --- Parts 1, 2, 3: Giant 2x2 Multicolor Bevelled Scroller (Rows 19..20) ---
update_scroll_2x2:
    lda scroll_paused
    bne u2_done

    lda sc2x2_x
    sec
    sbc #$02
    sta sc2x2_x
    bpl u2_reg

    clc
    adc #$08
    sta sc2x2_x

    ; Shift Rows 19 & 20 left by 1 char
    ldx #$00
u2_shift:
    lda ROW19 + 1,x
    sta ROW19,x
    lda ROW20 + 1,x
    sta ROW20,x
    inx
    cpx #$27
    bne u2_shift

u2_fetch:
    ldy #$00
    lda (sc2x2_ptr_lo),y
    cmp #$FF
    bne u2_got_char
    lda #<scroll2x2_text
    sta sc2x2_ptr_lo
    lda #>scroll2x2_text
    sta sc2x2_ptr_hi
    jmp u2_fetch

u2_got_char:
    and #$3F
    ora sc2x2_half          ; +$00 left half, +$40 right half
    sta ROW19 + 39
    ora #$80                ; +$80 bottom half
    sta ROW20 + 39

    lda sc2x2_half
    eor #$40
    sta sc2x2_half
    bne u2_reg              ; Only advance text pointer after right half!

    inc sc2x2_ptr_lo
    bne u2_reg
    inc sc2x2_ptr_hi

u2_reg:
    lda sc2x2_x
    and #$07
    ora #$D0                ; Multicolor ON ($10) + 38-col ($C0)
    sta sc2x2_reg
u2_done:
    rts

; --- Reverse 1x1 Mini-Scroller (Left-to-Right on Row 23, All Parts) ---
update_rev_scroll:
    lda scroll_paused
    bne urs_done

    inc rev_x
    lda rev_x
    cmp #$08
    bcc urs_reg
    lda #$00
    sta rev_x

    ldx #$26
urs_shift:
    lda ROW23,x
    sta ROW23 + 1,x
    dex
    bpl urs_shift

urs_fetch:
    ldy #$00
    lda (rev_ptr_lo),y
    cmp #$FF
    bne urs_put
    lda #<rev_scrolltext
    sta rev_ptr_lo
    lda #>rev_scrolltext
    sta rev_ptr_hi
    jmp urs_fetch

urs_put:
    sta ROW23
    inc rev_ptr_lo
    bne urs_reg
    inc rev_ptr_hi

urs_reg:
    lda rev_x
    and #$07
    ora #$C0
    sta rev_x_reg
urs_done:
    rts

; --- Color-Wash Engine (Adapts to Current Part!) ---
update_color_wash:
    lda theme_idx
    asl
    asl
    asl
    asl
    sta tmp0

    ldx #$27
ucw_loop:
    txa
    clc
    adc wash_phase
    and #$0F
    ora tmp0
    tay
    lda text_themes,y
    sta tmp1

    ; Reverse scroller always active
    txa
    sec
    sbc wash_phase
    and #$0F
    ora tmp0
    tay
    lda text_themes,y
    sta COL23,x

    lda current_part
    bne ucw_not_p0

    ; Part 0: COL11, COL12, COL16, COL17 + Water reflection COL19, COL20
    lda tmp1
    sta COL11,x
    sta COL16,x
    sta COL17,x
    txa
    clc
    adc wash_phase
    adc #$04
    and #$0F
    ora tmp0
    tay
    lda text_themes,y
    sta COL12,x

    txa
    sec
    sbc water_phase
    and #$0F
    tay
    lda water_wash_tab,y
    sta COL19,x
    eor #$08
    and #$0F
    ora #$06
    sta COL20,x
    jmp ucw_next

ucw_not_p0:
    ; Parts 1, 2, 3: Wash 2x2 Multicolor Scroller (COL19 & COL20, bit 3 = 1!)
    txa
    clc
    adc wash_phase
    and #$0F
    tay
    lda mc2x2_wash_tab,y
    sta COL19,x
    sta COL20,x

    lda current_part
    cmp #$03
    beq ucw_p3
    ; Parts 1 & 2 header is on COL8
    lda tmp1
    sta COL8,x
    jmp ucw_next

ucw_p3:
    ; Part 3 header on COL11 + Greetings on COL15 & COL16
    lda tmp1
    sta COL11,x
    sta COL15,x
    lda #$01
    sta COL16,x

ucw_next:
    dex
    bmi ucw_done_loop
    jmp ucw_loop
ucw_done_loop:

    lda frame_lo
    and #$01
    bne ucw_skip
    inc wash_phase
ucw_skip:
    inc water_phase
    rts

; --- Real-Time 3-Voice SID VU Equalizer (Row 13 in Parts 0 & 3) ---
update_sid_vu:
    lda SID_V1_HI
    cmp vu_prev1
    beq uv_dec1
    sta vu_prev1
    lda #$08
    sta vu_val1
    jmp uv_chk2
uv_dec1:
    lda vu_decay
    bne uv_chk2
    lda vu_val1
    beq uv_chk2
    dec vu_val1

uv_chk2:
    lda SID_V2_HI
    cmp vu_prev2
    beq uv_dec2
    sta vu_prev2
    lda #$08
    sta vu_val2
    jmp uv_chk3
uv_dec2:
    lda vu_decay
    bne uv_chk3
    lda vu_val2
    beq uv_chk3
    dec vu_val2

uv_chk3:
    lda SID_V3_HI
    cmp vu_prev3
    beq uv_dec3
    sta vu_prev3
    lda #$08
    sta vu_val3
    jmp uv_draw
uv_dec3:
    lda vu_decay
    bne uv_draw
    lda vu_val3
    beq uv_draw
    dec vu_val3

uv_draw:
    lda vu_decay
    eor #$01
    sta vu_decay

    lda current_part
    beq uv_do_draw
    cmp #$03
    beq uv_do_draw
    rts

uv_do_draw:
    lda vu_val1
    ldx #$00
    jsr draw_vu_bar
    lda vu_val2
    ldx #$0D
    jsr draw_vu_bar
    lda vu_val3
    ldx #$1A
    jsr draw_vu_bar
    rts

draw_vu_bar:
    sta tmp0
    stx tmp1
    ldy #$00
dvb_loop:
    tya
    cmp tmp0
    bcc dvb_full
    lda #$60
    jmp dvb_put
dvb_full:
    lda #$68
dvb_put:
    ldx tmp1
    sta ROW13 + 4,x
    lda vu_led_cols,y
    sta COL13 + 4,x
    inc tmp1
    iny
    cpy #$08
    bne dvb_loop
    rts

vu_led_cols:
    !byte $05, $05, $0D, $0D, $07, $07, $0A, $02

; --- Part 3 Finale: Horizontal Typewriter Wipe for Scene Greetings ---
update_greets_pages:
    lda greets_col
    cmp #$28
    bcs ugp_hold

    ; Reveal 1 column per frame!
    ldx greets_idx
    lda greets_off_tab,x
    clc
    adc greets_col
    tay
    ldx greets_col
    lda greets_top_tab,y
    sta ROW15,x
    lda greets_bot_tab,y
    sta ROW16,x
    inc greets_col
    rts

ugp_hold:
    inc greets_tick
    lda greets_tick
    cmp #$90
    bcc ugp_done
    lda #$00
    sta greets_tick
    sta greets_col
    inc greets_idx
    lda greets_idx
    and #$03
    sta greets_idx
ugp_done:
    rts

greets_off_tab:
    !byte 0, 40, 80, 120

; --- Twinkling Parallax Starfield (Row 22 in All Parts + Row 14 in Part 0/3) ---
update_starfield:
    inc star_tick
    lda star_tick
    and #$01
    bne usf_done

    ldx #$09
usf_loop:
    ldy star_x2,x
    lda #$20
    sta ROW22,y

    lda current_part
    beq usf_clr14
    cmp #$03
    bne usf_move
usf_clr14:
    ldy star_x1,x
    lda #$20
    sta ROW14,y

usf_move:
    dec star_x1,x
    bpl usf_ok1
    lda #$27
    sta star_x1,x
usf_ok1:
    lda star_tick
    and #$02
    beq usf_ok2
    dec star_x2,x
    bpl usf_ok2
    lda #$27
    sta star_x2,x
usf_ok2:
    txa
    clc
    adc star_tick
    and #$03
    tay
    lda star_glyphs,y
    sta tmp1
    lda star_cols,y
    sta tmp0

    ldy star_x2,x
    lda tmp1
    sta ROW22,y
    lda tmp0
    sta COL22,y

    lda current_part
    beq usf_put14
    cmp #$03
    bne usf_next
usf_put14:
    ldy star_x1,x
    lda tmp1
    sta ROW14,y
    lda tmp0
    sta COL14,y

usf_next:
    dex
    bpl usf_loop
usf_done:
    rts

star_x1:
    !byte 3, 7, 12, 16, 20, 25, 29, 33, 36, 39
star_x2:
    !byte 5, 10, 14, 19, 23, 27, 31, 34, 38, 1
star_glyphs:
    !byte $69, $6A, $6B, $6C
star_cols:
    !byte $0B, $0C, $0F, $01

; --- Part Sequencer & Keyboard / Joystick Input ---
check_input:
    lda flash_timer
    beq ci_no_flash
    dec flash_timer
ci_no_flash:
    inc frame_lo
    bne ci_timer
    inc frame_hi

ci_timer:
    ; Auto-advance demo part every 640 frames (~12.8 seconds)
    lda scroll_paused
    bne ci_keys
    inc part_timer_lo
    bne ci_keys
    inc part_timer_hi
    lda part_timer_hi
    cmp #$03
    bcc ci_keys
    lda #$00
    sta part_timer_lo
    sta part_timer_hi
    jsr advance_part

ci_keys:
    ; Row 7 ($7F): Space (bit 4), '1' (bit 0), '2' (bit 3)
    lda #$7F
    sta $dc00
    lda $dc01
    sta tmp0
    and #$10
    beq ci_trig_next        ; Space -> next part!
    lda tmp0
    and #$01
    beq ci_trig_p0          ; '1' -> Part 0!
    lda tmp0
    and #$08
    beq ci_trig_p1          ; '2' -> Part 1!

    ; Row 1 ($FD): '3' (bit 0), '4' (bit 3)
    lda #$FD
    sta $dc00
    lda $dc01
    sta tmp0
    and #$01
    beq ci_trig_p2          ; '3' -> Part 2!
    lda tmp0
    and #$08
    beq ci_trig_p3          ; '4' -> Part 3!

    ; Row 2 ($FB): 'T' (bit 6) -> Theme!
    lda #$FB
    sta $dc00
    lda $dc01
    and #$40
    beq ci_trig_theme

    ; Row 0 ($FE): F1 (bit 4) -> Pause, F3 (bit 5) -> Theme!
    lda #$FE
    sta $dc00
    lda $dc01
    sta tmp0
    and #$10
    beq ci_trig_pause
    lda tmp0
    and #$20
    beq ci_trig_theme

    ; Joystick Port 2 Fire ($DC00 bit 4 == 0)
    lda #$FF
    sta $dc00
    lda $dc00
    and #$10
    beq ci_trig_next

    lda #$00
    sta key_lock
    jmp ci_restore

ci_trig_next:
    lda key_lock
    bne ci_restore
    inc key_lock
    lda #$00
    sta part_timer_lo
    sta part_timer_hi
    jsr advance_part
    jmp ci_restore

ci_trig_p0:
    lda #$00
    jmp ci_set_part
ci_trig_p1:
    lda #$01
    jmp ci_set_part
ci_trig_p2:
    lda #$02
    jmp ci_set_part
ci_trig_p3:
    lda #$03
ci_set_part:
    ldx key_lock
    bne ci_restore
    inc key_lock
    sta current_part
    lda #$00
    sta part_timer_lo
    sta part_timer_hi
    jsr setup_part
    jmp ci_restore

ci_trig_theme:
    lda key_lock
    bne ci_restore
    inc key_lock
    inc theme_idx
    lda theme_idx
    and #$03
    sta theme_idx
    jmp ci_restore

ci_trig_pause:
    lda key_lock
    bne ci_restore
    inc key_lock
    lda scroll_paused
    eor #$01
    sta scroll_paused

ci_restore:
    lda #$FF
    sta $dc00
    rts

advance_part:
    inc current_part
    lda current_part
    and #$03
    sta current_part
    jsr setup_part
    rts
