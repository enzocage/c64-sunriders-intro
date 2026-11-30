; Main Frame Effects: Scrollers, Copper Bars, Color Wash, SID VU, Sprites, Starfield, Input

; --- Copper Raster Bar Renderer (3 overlapping 10-line bars in 32-line buffer) ---
render_copper_bars:
    ldx #$1F
    lda #$00
clr_cbuf:
    sta copper_buf,x
    dex
    bpl clr_cbuf

    ; Bar 3 (Green/Gold)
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

    ; Bar 2 (Blue/Cyan)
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

    ; Bar 1 (Active Theme, on top)
    lda theme_idx
    asl
    sta tmp0
    asl
    asl
    clc
    adc tmp0            ; theme_idx * 10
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
    rts

; --- 1x2 Main Scroller + Synchronized Water Reflection ---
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

    ; Shift Rows 16, 17, 19, 20 left by 1 char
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
    bne ums_not_s3
    lda #$03
    sta scroll_speed
    jmp ums_adv_ctrl
ums_not_s3:
    cmp #$F5
    bne ums_draw_char
    jsr next_theme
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

; --- Reverse 1x1 Mini-Scroller (Left-to-Right on Row 23) ---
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

; --- Color-Wash Engine (Info Lines, 1x2 Scroller, Water Reflection, Reverse Scroller) ---
update_color_wash:
    lda theme_idx
    asl
    asl
    asl
    asl
    sta tmp0            ; base offset in text_themes (0, 16, 32, 48)

    ldx #$27
ucw_loop:
    ; Info 1 & 2 + Main 1x2 Scroller
    txa
    clc
    adc wash_phase
    and #$0F
    ora tmp0
    tay
    lda text_themes,y
    sta COL11,x
    sta COL16,x
    sta COL17,x

    ; Info 2 shifted phase
    txa
    clc
    adc wash_phase
    clc
    adc #$04
    and #$0F
    ora tmp0
    tay
    lda text_themes,y
    sta COL12,x

    ; Water reflection shimmering cyan/blue wave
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

    ; Reverse scroller opposite direction wash
    txa
    sec
    sbc wash_phase
    and #$0F
    ora tmp0
    tay
    lda text_themes,y
    sta COL23,x

    dex
    bpl ucw_loop

    lda frame_lo
    and #$01
    bne ucw_skip
    inc wash_phase
ucw_skip:
    inc water_phase
    rts

; --- Real-Time 3-Voice SID VU Equalizer (Row 13) ---
update_sid_vu:
    ; Voice 1 ($CDF5)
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
    ; Voice 2 ($CDFC)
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
    ; Voice 3 ($CE03)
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

    ; Draw 3 bars of 8 chars each at ROW13+4, +17, +30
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

; Input: A = level (0..8), X = offset (0, 13, 26)
draw_vu_bar:
    sta tmp0
    stx tmp1
    ldy #$00
dvb_loop:
    tya
    cmp tmp0
    bcc dvb_full
    lda #$60            ; empty bar slot
    jmp dvb_put
dvb_full:
    lda #$68            ; full LED block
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

; --- 8 Multicolor 3D Lissajous Sprites (Y = 144..224) ---
update_sprites:
    lda #$00
    sta tmp0            ; $D010 MSB accumulator
    ldx #$00
uspr_loop:
    ; Phase offset for trail
    txa
    asl
    asl
    asl
    sta tmp1            ; i * 8
    lda spr_phase
    sec
    sbc tmp1
    tay

    ; X coordinate
    lda sin_spr_x_lo,y
    pha
    txa
    asl
    tay
    pla
    sta $d000,y

    ; Check MSB
    lda spr_phase
    sec
    sbc tmp1
    tay
    lda sin_spr_x_msb,y
    beq uspr_no_msb
    lda tmp0
    ora bit_mask,x
    sta tmp0
uspr_no_msb:
    ; Y coordinate (different harmonic step)
    txa
    asl
    asl
    clc
    adc tmp1
    sta tmp2
    lda spr_phase
    sec
    sbc tmp2
    tay
    lda sin_spr_y,y
    pha
    txa
    asl
    tay
    pla
    sta $d001,y

    ; Animated depth-scaled sprite frame ($60..$67)
    txa
    clc
    adc spr_anim
    and #$07
    ora #$60
    sta SPR_PTRS,x

    inx
    cpx #$08
    bne uspr_loop

    lda tmp0
    sta $d010

    inc spr_phase
    lda frame_lo
    and #$03
    bne uspr_done
    inc spr_anim
uspr_done:
    rts

bit_mask:
    !byte $01, $02, $04, $08, $10, $20, $40, $80

; --- Twinkling Parallax Starfield (Rows 14 & 22) ---
update_starfield:
    inc star_tick
    lda star_tick
    and #$01
    bne usf_done

    ; Move & twinkle 12 stars
    ldx #$0B
usf_loop:
    ; Clear old star on Row 14
    ldy star_x1,x
    lda #$20
    sta ROW14,y
    ; Clear old star on Row 22
    ldy star_x2,x
    sta ROW22,y

    ; Move Row 14 (speed 1)
    dec star_x1,x
    bpl usf_ok1
    lda #$27
    sta star_x1,x
usf_ok1:
    ; Move Row 22 (speed 2 on even frames)
    lda star_tick
    and #$02
    beq usf_ok2
    dec star_x2,x
    bpl usf_ok2
    lda #$27
    sta star_x2,x
usf_ok2:
    ; Draw star with twinkle glyph ($69..$6C) and color
    txa
    clc
    adc star_tick
    and #$03
    tay
    lda star_glyphs,y
    pha
    lda star_cols,y
    sta tmp0

    ldy star_x1,x
    pla
    sta ROW14,y
    pha
    lda tmp0
    sta COL14,y

    ldy star_x2,x
    pla
    sta ROW22,y
    lda tmp0
    sta COL22,y

    dex
    bpl usf_loop
usf_done:
    rts

star_x1:
    !byte 2, 6, 10, 14, 18, 22, 26, 30, 33, 36, 38, 12
star_x2:
    !byte 4, 9, 13, 17, 21, 25, 29, 32, 35, 39, 7, 19
star_glyphs:
    !byte $69, $6A, $6B, $6C
star_cols:
    !byte $0B, $0C, $0F, $01

; --- Keyboard / Joystick Controls & Auto-Theme Cycle ---
check_input:
    ; Auto-cycle theme every 512 frames (~10 sec)
    inc frame_lo
    bne ci_no_auto
    inc frame_hi
    lda frame_hi
    and #$01
    bne ci_no_auto
    jsr next_theme
ci_no_auto:
    ; Check Spacebar (row 7 col 4 -> $DC00 = $7F, $DC01 bit 4 == 0)
    lda #$7F
    sta $dc00
    lda $dc01
    and #$10
    beq ci_pressed

    ; Check Joystick Port 2 Fire ($DC00 bit 4 == 0)
    lda #$FF
    sta $dc00
    lda $dc00
    and #$10
    beq ci_pressed

    ; Check F1 key (row 0 col 4 -> $DC00 = $FE, $DC01 bit 4 == 0)
    lda #$FE
    sta $dc00
    lda $dc01
    and #$10
    bne ci_release
    lda key_lock
    bne ci_restore
    lda #$01
    sta key_lock
    lda scroll_paused
    eor #$01
    sta scroll_paused
    jmp ci_restore

ci_pressed:
    lda key_lock
    bne ci_restore
    lda #$01
    sta key_lock
    jsr next_theme
    jmp ci_restore

ci_release:
    lda #$00
    sta key_lock
ci_restore:
    lda #$FF
    sta $dc00
    rts

next_theme:
    inc theme_idx
    lda theme_idx
    and #$03
    sta theme_idx
    rts
