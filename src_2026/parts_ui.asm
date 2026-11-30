; ============================================================================
; 6-Part Setup, 2x2 & Reverse Scrollers, Color-Wash, VU, Starfield, Keys 1-6
; ============================================================================

part_hdr_off:
    !byte 0, 40, 80, 120, 160, 200

floor_depth_cols:
    !byte $04, $0E, $03, $0D, $07, $01

lab_spec_cols:
    !byte $02, $08, $07, $0D, $05

; --- Initialize Viewport (Rows 8..17) for current_part (0..5) ---
setup_part:
    lda #$04
    sta flash_timer
    lda #$00
    sta dirty_cnt
    sta greets_col
    sta greets_tick

    ; Clear only Rows 8..17 (400 bytes) so 2x2 & Reverse Scrollers flow seamlessly!
    ldx #$00
sp_clr1:
    lda #$20
    sta ROW8,x
    lda #$00
    sta COL8,x
    inx
    cpx #$C8                ; 200 bytes
    bne sp_clr1

    ldx #$00
sp_clr2:
    lda #$20
    sta ROW8 + 200,x
    lda #$00
    sta COL8 + 200,x
    inx
    cpx #$C8                ; 200 bytes
    bne sp_clr2

    ; Copy 40-char Part Header into ROW8
    ldx current_part
    ldy part_hdr_off,x
    ldx #$00
sp_hdr:
    lda part_headers_tab,y
    sta ROW8,x
    iny
    inx
    cpx #$28
    bne sp_hdr

    ; Part-specific viewport setup
    lda current_part
    bne sp_not0
    ; Part 0: Pre-fill both halves of 2D Color Plasma
    jsr fx_part0_plasma
    jsr fx_part0_plasma
    rts

sp_not0:
    cmp #$01
    bne sp_not1
    ; Part 1: Pre-fill both halves of Rotozoomer
    jsr fx_part1_rotozoom
    jsr fx_part1_rotozoom
    rts

sp_not1:
    cmp #$02
    bne sp_not2
    ; Part 2: 3D Checkerboard Floor - Horizon Glow on ROW11 + Depth Fog Colors COL12..COL17
    ldx #$27
sp_p2_hor:
    lda #$AE
    sta ROW11,x
    lda #$08
    sta COL11,x
    dex
    bpl sp_p2_hor

    ; Twinkling sky stars in ROW9 & ROW10
    ldx #$07
sp_p2_sky:
    ldy sky_star_cols_x,x
    lda #$6A
    sta ROW9,y
    lda #$6B
    sta ROW10 + 2,y
    lda #$0F
    sta COL9,y
    lda #$01
    sta COL10 + 2,y
    dex
    bpl sp_p2_sky

    ; Depth fog colors for ground rows 0..5 (COL12..COL17)
    ldx #$00
sp_p2_fog_r:
    lda vp_col_lo + 3,x
    sta ptr_lo
    lda vp_col_hi + 3,x
    sta ptr_hi
    lda floor_depth_cols,x
    ldy #$27
sp_p2_fog_c:
    sta (ptr_lo),y
    dey
    bpl sp_p2_fog_c
    inx
    cpx #$06
    bne sp_p2_fog_r
    rts

sp_not2:
    cmp #$03
    bne sp_not3
    ; Part 3: 3D Solid Twister - subtle space stars on left/right margins
    ldx #$07
sp_p3_stars:
    lda vp_scr_lo,x
    sta ptr_lo
    lda vp_scr_hi,x
    sta ptr_hi
    lda vp_col_lo,x
    sta ptr2_lo
    lda vp_col_hi,x
    sta ptr2_hi
    ldy tw_star_l,x
    lda #$69
    sta (ptr_lo),y
    lda #$0C
    sta (ptr2_lo),y
    ldy tw_star_r,x
    lda #$6A
    sta (ptr_lo),y
    lda #$0F
    sta (ptr2_lo),y
    dex
    bpl sp_p3_stars
    rts

sp_not3:
    cmp #$04
    beq sp_do4
    jmp sp_part5
sp_do4:
    ; Part 4: Elysium "The Lab" HUD Panels (inward of outer sprite columns!)
    ldx #$05
sp_p4_lbl:
    lda lab_left_lbl,x
    sta ROW9 + 3,x
    lda #$03
    sta COL9 + 3,x
    lda lab_right_lbl,x
    sta ROW9 + 31,x
    lda #$03
    sta COL9 + 31,x
    dex
    bpl sp_p4_lbl

    ; Left Spectrum Bar Colors (Rows 11..15, Cols 3, 5, 7)
    ldx #$00
sp_p4_sc:
    lda vp_col_lo + 2,x
    sta ptr_lo
    lda vp_col_hi + 2,x
    sta ptr_hi
    lda lab_spec_cols,x
    ldy #$03
    sta (ptr_lo),y
    ldy #$05
    sta (ptr_lo),y
    ldy #$07
    sta (ptr_lo),y
    inx
    cpx #$05
    bne sp_p4_sc

    ; Right Hex Readout Labels ("1:$", "2:$", "3:$" on Rows 11, 13, 15 Cols 31..33)
    lda #$F1
    sta ROW11 + 31
    lda #$F2
    sta ROW13 + 31
    lda #$F3
    sta ROW15 + 31
    lda #$FA
    sta ROW11 + 32
    sta ROW13 + 32
    sta ROW15 + 32
    lda #$E4
    sta ROW11 + 33
    sta ROW13 + 33
    sta ROW15 + 33

    ldx #$04
sp_p4_hc:
    lda #$0E
    sta COL11 + 31,x
    sta COL13 + 31,x
    sta COL15 + 31,x
    dex
    bpl sp_p4_hc
    lda #$01
    sta COL11 + 34
    sta COL11 + 35
    sta COL13 + 34
    sta COL13 + 35
    sta COL15 + 34
    sta COL15 + 35
    rts

sp_part5:
    ; Part 5: 3D Vortex + 2026 Hall of Fame Plaque
    ldx #$00
sp_p5_c1:
    lda tunnel_col_tab,x
    sta COL9,x
    lda tunnel_col_tab + 240,x
    sta COL15,x
    inx
    cpx #$78                ; 120 bytes
    bne sp_p5_c1

    ldx #$27
sp_p5_c2:
    lda #$07
    sta COL12,x
    lda #$01
    sta COL13,x
    lda #$0B
    sta COL14,x
    lda #$AD
    sta ROW14,x
    dex
    bpl sp_p5_c2
    rts

sky_star_cols_x:
    !byte 2, 7, 13, 18, 23, 28, 33, 36
tw_star_l:
    !byte 2, 7, 4, 9, 1, 6, 3, 8
tw_star_r:
    !byte 30, 35, 32, 37, 29, 34, 31, 38

; ============================================================================
; Giant 2x2 Multicolor Bevelled Scroller (shackled_xy_multi on Rows 19..20)
; ============================================================================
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
    ora sc2x2_half
    sta ROW19 + 39
    ora #$80
    sta ROW20 + 39

    lda sc2x2_half
    eor #$40
    sta sc2x2_half
    bne u2_reg

    inc sc2x2_ptr_lo
    bne u2_reg
    inc sc2x2_ptr_hi

u2_reg:
    lda sc2x2_x
    and #$07
    ora #$D0
    sta sc2x2_reg
u2_done:
    rts

; ============================================================================
; Reverse 1x1 Mini-Scroller (Left-to-Right on Row 23)
; ============================================================================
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

; ============================================================================
; Color-Wash Engine (Header Row 8, 2x2 Scroller Rows 19..20, Reverse Row 23)
; ============================================================================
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
    sta COL8,x
    lda current_part
    cmp #$05
    bne ucw_not5
    lda text_themes,y
    sta COL12,x
ucw_not5:

    txa
    clc
    adc wash_phase
    and #$0F
    tay
    lda mc2x2_wash_tab,y
    sta COL19,x
    sta COL20,x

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
    bne ucw_done
    inc wash_phase
ucw_done:
    rts

; ============================================================================
; Live 3-Voice SID VU Tracker (Suggest.sid $CDF5, $CDFC, $CE03)
; ============================================================================
update_sid_vu:
    lda SID_V1_HI
    cmp vu_prev1
    beq uv_d1
    sta vu_prev1
    lda #$08
    sta vu_val1
    jmp uv_c2
uv_d1:
    lda vu_decay
    bne uv_c2
    lda vu_val1
    beq uv_c2
    dec vu_val1

uv_c2:
    lda SID_V2_HI
    cmp vu_prev2
    beq uv_d2
    sta vu_prev2
    lda #$08
    sta vu_val2
    jmp uv_c3
uv_d2:
    lda vu_decay
    bne uv_c3
    lda vu_val2
    beq uv_c3
    dec vu_val2

uv_c3:
    lda SID_V3_HI
    cmp vu_prev3
    beq uv_d3
    sta vu_prev3
    lda #$08
    sta vu_val3
    jmp uv_fin
uv_d3:
    lda vu_decay
    bne uv_fin
    lda vu_val3
    beq uv_fin
    dec vu_val3

uv_fin:
    lda vu_decay
    eor #$01
    sta vu_decay
    rts

; ============================================================================
; Twinkling Starfield on Row 22
; ============================================================================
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

    lda star_tick
    and #$02
    beq usf_put
    dec star_x2,x
    bpl usf_put
    lda #$27
    sta star_x2,x
usf_put:
    txa
    clc
    adc star_tick
    and #$03
    tay
    lda star_glyphs,y
    pha
    lda star_cols,y
    ldy star_x2,x
    sta COL22,y
    pla
    sta ROW22,y
    dex
    bpl usf_loop
usf_done:
    rts

star_x2:     !byte 3, 8, 12, 17, 21, 25, 29, 33, 37, 39
star_glyphs: !byte $69, $6A, $6B, $6C
star_cols:   !byte $0B, $0C, $0F, $01

; ============================================================================
; 6-Part Sequencer & Keyboard (Keys 1-6, Space, T, F1) + Joystick 2 Fire
; ============================================================================
check_input:
    lda flash_timer
    beq ci_nf
    dec flash_timer
ci_nf:
    inc frame_lo
    bne ci_tmr
    inc frame_hi

ci_tmr:
    ; Auto-advance through all 6 parts every 560 frames (~11.2s)
    lda scroll_paused
    bne ci_keys
    inc part_timer_lo
    bne ci_keys
    inc part_timer_hi
    lda part_timer_hi
    cmp #$02
    bcc ci_keys
    lda part_timer_lo
    cmp #$30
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
    beq ci_trig_next
    lda tmp0
    and #$01
    beq ci_trig_p0
    lda tmp0
    and #$08
    beq ci_trig_p1

    ; Row 1 ($FD): '3' (bit 0), '4' (bit 3)
    lda #$FD
    sta $dc00
    lda $dc01
    sta tmp0
    and #$01
    beq ci_trig_p2
    lda tmp0
    and #$08
    beq ci_trig_p3

    ; Row 2 ($FB): '5' (bit 0), '6' (bit 3), 'T' (bit 6)
    lda #$FB
    sta $dc00
    lda $dc01
    sta tmp0
    and #$01
    beq ci_trig_p4
    lda tmp0
    and #$08
    beq ci_trig_p5
    lda tmp0
    and #$40
    beq ci_trig_theme

    ; Row 0 ($FE): F1 (bit 4), F3 (bit 5)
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
    jmp ci_set_p
ci_trig_p1:
    lda #$01
    jmp ci_set_p
ci_trig_p2:
    lda #$02
    jmp ci_set_p
ci_trig_p3:
    lda #$03
    jmp ci_set_p
ci_trig_p4:
    lda #$04
    jmp ci_set_p
ci_trig_p5:
    lda #$05
ci_set_p:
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
    cmp #$06
    bcc ap_ok
    lda #$00
    sta current_part
ap_ok:
    jsr setup_part
    rts
