; ============================================================================
; 8-Logo LZ/RLE Switcher, Part Setup, Permanent Scrollers & Input (Demo #4)
; ============================================================================

; --- Unpack & Install Any of the 8 Logos (A = 0..7) into $6000 / $4400 / $D800 ---
install_logo:
    and #$07
    sta current_logo
    tax
    lda logo_pack_lo,x
    sta ptr0_lo
    lda logo_pack_hi,x
    sta ptr0_hi

    lda #<LOGO_UNPACK
    sta ptr1_lo
    lda #>LOGO_UNPACK
    sta ptr1_hi

lz_loop:
    ldy #$00
    lda (ptr0_lo),y
    beq lz_done
    inc ptr0_lo
    bne lz_c1
    inc ptr0_hi
lz_c1:
    cmp #$80
    bcc lz_literal
    cmp #$C0
    bcc lz_rle

    ; $C0..$FF: LZ backward copy of (cmd - $BD) bytes from (ptr1 - offset)
    sec
    sbc #$BD
    tax                     ; count 3..66
    lda (ptr0_lo),y         ; offset 1..255
    sta tmp0
    inc ptr0_lo
    bne lz_c2
    inc ptr0_hi
lz_c2:
    lda ptr1_lo
    sec
    sbc tmp0
    sta ptr2_lo
    lda ptr1_hi
    sbc #$00
    sta ptr2_hi
lz_cp_back:
    lda (ptr2_lo),y
    sta (ptr1_lo),y
    inc ptr2_lo
    bne lz_cb1
    inc ptr2_hi
lz_cb1:
    inc ptr1_lo
    bne lz_cb2
    inc ptr1_hi
lz_cb2:
    dex
    bne lz_cp_back
    jmp lz_loop

    ; $80..$BF: RLE repeat next byte (cmd - $7E) times (2..65)
lz_rle:
    sec
    sbc #$7E
    tax                     ; count 2..65
    lda (ptr0_lo),y
    sta tmp0
    inc ptr0_lo
    bne lz_r1
    inc ptr0_hi
lz_r1:
    lda tmp0
lz_rle_fill:
    sta (ptr1_lo),y
    inc ptr1_lo
    bne lz_rf1
    inc ptr1_hi
lz_rf1:
    dex
    bne lz_rle_fill
    jmp lz_loop

    ; $01..$7F: Literal copy of A bytes
lz_literal:
    tax
lz_lit_cp:
    lda (ptr0_lo),y
    sta (ptr1_lo),y
    inc ptr0_lo
    bne lz_lc1
    inc ptr0_hi
lz_lc1:
    inc ptr1_lo
    bne lz_lc2
    inc ptr1_hi
lz_lc2:
    dex
    bne lz_lit_cp
    jmp lz_loop

lz_done:
    ; Copy unpacked 2240B bitmap ($9300..$9BBF) -> $6000..$68BF
    lda #$93
    sta ptr0_hi
    lda #$60
    sta ptr1_hi
    lda #$00
    sta ptr0_lo
    sta ptr1_lo
    ldx #$08                ; 8 full pages (2048 B)
il_bmp_pg:
    ldy #$00
il_bmp_b:
    lda (ptr0_lo),y
    sta (ptr1_lo),y
    iny
    bne il_bmp_b
    inc ptr0_hi
    inc ptr1_hi
    dex
    bne il_bmp_pg

    ; Remaining 192 ($C0) bitmap bytes ($9B00..$9BBF -> $6800..$68BF)
    ldy #$00
il_bmp_rem:
    lda $9B00,y
    sta $6800,y
    iny
    cpy #$C0
    bcc il_bmp_rem

    ; Copy 280B Screen ($9BC0..$9CD7 -> $4400..$4517) & 280B Color ($9CD8..$9DEF -> $D800..$D917)
    ldy #$00
il_sc_p1:
    lda $9BC0,y
    sta SCREEN_RAM,y
    lda $9CD8,y
    sta COLOR_RAM,y
    iny
    bne il_sc_p1

    ldy #$00
il_sc_p2:
    lda $9CC0,y
    sta SCREEN_RAM + 256,y
    lda $9DD8,y
    sta COLOR_RAM + 256,y
    iny
    cpy #$18
    bcc il_sc_p2
    rts

; ============================================================================
; Setup Active Demo Part (current_part in 0..5)
; ============================================================================
setup_part:
    lda #$03
    sta flash_timer
    lda #$00
    sta logo_swapped
    sta sprite_xexp
    sta sprite_yexp
    sta $d017
    sta $d01d
    sta $d01b

    ; Install signature logo (0..5) for Parts 1..6!
    lda current_part
    jsr install_logo

    ; Clear Row 7 & Row 20 copper divider rows + Rows 9..19 viewport (440 bytes) to $60 space
    ldx #$27
sp_clr_div:
    lda #$60
    sta ROW7,x
    sta ROW20,x
    sta ROW24,x
    lda #$00
    sta COL7,x
    sta COL20,x
    sta COL24,x
    dex
    bpl sp_clr_div

    ldx #$00
sp_clr_vp1:
    lda #$60
    sta ROW9,x
    sta ROW9 + 200,x
    lda #$01
    sta COL9,x
    sta COL9 + 200,x
    inx
    cpx #$F0                ; 240 -> covers 0..439!
    bcc sp_clr_vp1

    ; Copy 40-char Dead-Test Part Header to Row 8
    lda current_part
    asl
    tax
    lda part_hdr_ptrs,x
    sta ptr0_lo
    lda part_hdr_ptrs + 1,x
    sta ptr0_hi
    ldy #$27
sp_hdr_cp:
    lda (ptr0_lo),y
    sta ROW8,y
    lda hdr_col_grad,y
    sta COL8,y
    dey
    bpl sp_hdr_cp

    ; Enable all 8 Multicolor Sprites by default
    lda #$FF
    sta sprite_enable
    sta $d01c
    lda #$06
    sta $d025
    lda #$01
    sta $d026

    lda current_part
    beq sp_p0
    cmp #$01
    beq sp_p1
    cmp #$02
    beq sp_p2
    cmp #$03
    beq sp_p3
    cmp #$04
    beq sp_p4_go
    jmp sp_p5
sp_p4_go:
    jmp sp_p4

sp_p0:
    ; Part 1: Big Extra 4x4 Scrollline + 4 Sprites in front / 4 behind ($D01B = $F0) + Starfield rows
    lda #$F0
    sta $d01b
    lda #$09
    sta $d025
    ldx #$07
sp_p0_stars:
    ldy star_cols_x,x
    lda #$6A
    sta ROW9,y
    sta ROW18,y
    lda #$6B
    sta ROW11,y
    sta ROW16,y
    lda #$69
    sta ROW19,y
    lda #$07
    sta COL9,y
    sta COL18,y
    lda #$03
    sta COL11,y
    sta COL16,y
    lda #$0E
    sta COL19,y
    dex
    bpl sp_p0_stars
    rts

sp_p1:
    ; Part 2: Moving Color Bars + Center Chrome Divider on Row 14
    ldx #$27
sp_p1_div:
    lda #$6E
    sta ROW14,x
    lda #$01
    sta COL14,x
    dex
    bpl sp_p1_div
    rts

sp_p2:
    ; Part 3: Pre-populate all 3 interleaved passes of Rotating Checkerboard Patterns
    lda #$12
    sta p3_angle
    jsr fx_part2
    jsr fx_part2
    jmp fx_part2

sp_p3:
    ; Part 4: Ballblazer 3D Rotating Perspective Checkerboard!
    lda #$37                ; Enable Sprites 0,1,2 (Rotofoils + Plasmorb) & 4,5 (Goalposts)
    sta sprite_enable
    lda #$09
    sta $d025

    ; Twinkling stars in Ballblazer sky (Rows 9..11)
    ldx #$07
sp_p3_sky:
    ldy star_cols_x,x
    lda #$69
    sta ROW9,y
    lda #$6A
    sta ROW10,y
    lda #$0E
    sta COL9,y
    lda #$01
    sta COL10,y
    dex
    bpl sp_p3_sky

    ; Set authentic Ballblazer depth-shaded tile colors on Rows 12..19!
    ldx #$00
sp_p3_fcol:
    txa
    clc
    adc #$03
    tay
    lda vp_scr_lo,y
    sta ptr1_lo
    lda vp_col_hi,y
    sta ptr1_hi
    lda bb_row_cols_a,x
    ldy #$27
sp_p3_fc1:
    sta (ptr1_lo),y
    dey
    bpl sp_p3_fc1
    inx
    cpx #$08
    bcc sp_p3_fcol

    ; Pre-populate both even & odd perspective floor rows cleanly
    inc frame_lo
    jsr fx_part3
    dec frame_lo
    jmp fx_part3

sp_p4:
    ; Part 5: Gigantic 64px Hotline Mega-Scroller + Sprites BEHIND letters ($D01B = $FF)!
    lda #$FF
    sta $d01b
    ldx #$27
sp_p4_rails:
    lda #$6D
    sta ROW9,x
    sta ROW18,x
    lda #$6E
    sta ROW19,x
    lda #$03
    sta COL9,x
    sta COL18,x
    lda #$07
    sta COL19,x
    dex
    bpl sp_p4_rails
    rts

sp_p5:
    ; Part 6: 3D Colored Starfield Warp Zoom
    ldx #$1F
sp_p5_initz:
    lda star3d_init_z,x
    sta star_z,x
    cpx #$18
    bcs sp_p5_nx
    lda #$00
    sta star_erase_hi,x
sp_p5_nx:
    dex
    bpl sp_p5_initz
    rts

star_cols_x:
    !byte 3, 8, 13, 18, 22, 27, 32, 36

part_hdr_ptrs:
    !byte (part_hdr_0 & $FF), (part_hdr_0 >> 8)
    !byte (part_hdr_1 & $FF), (part_hdr_1 >> 8)
    !byte (part_hdr_2 & $FF), (part_hdr_2 >> 8)
    !byte (part_hdr_3 & $FF), (part_hdr_3 >> 8)
    !byte (part_hdr_4 & $FF), (part_hdr_4 >> 8)
    !byte (part_hdr_5 & $FF), (part_hdr_5 >> 8)

hdr_col_grad:
    !byte $09, $08, $0A, $07, $01, $01, $07, $07, $03, $03
    !byte $01, $01, $0D, $07, $01, $03, $0E, $03, $01, $07
    !byte $07, $01, $03, $0E, $03, $01, $07, $0D, $01, $01
    !byte $03, $03, $07, $07, $01, $01, $07, $0A, $08, $09

; ============================================================================
; Permanent Bottom 2x2 Multicolor Bevel Scroller (Rows 21..22, ALL 6 PARTS)
; ============================================================================
update_scroll_2x2:
    lda scroll_paused
    bne u2_wash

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
    lda ROW21 + 1,x
    sta ROW21,x
    lda ROW22 + 1,x
    sta ROW22,x
    inx
    cpx #$27
    bcc u2_shift

u2_fetch:
    ldy #$00
    lda (sc2x2_ptr_lo),y
    cmp #$FF
    bne u2_got_ch
    lda #<scroll2x2_text
    sta sc2x2_ptr_lo
    lda #>scroll2x2_text
    sta sc2x2_ptr_hi
    jmp u2_fetch

u2_got_ch:
    and #$3F
    ora sc2x2_half
    sta ROW21 + 39
    ora #$80
    sta ROW22 + 39

    lda sc2x2_half
    eor #$40
    sta sc2x2_half
    bne u2_reg

    inc sc2x2_ptr_lo
    bne u2_reg
    inc sc2x2_ptr_hi

u2_reg:
    lda sc2x2_x
    ora #$D0
    sta sc2x2_reg

u2_wash:
    inc wash_phase
    ldx #$27
u2_wloop:
    txa
    clc
    adc wash_phase
    lsr
    lsr
    and #$07
    tay
    lda sc2x2_mc_cols,y
    sta COL21,x
    sta COL22,x
    dex
    bpl u2_wloop
    rts

sc2x2_mc_cols:
    !byte $0F, $0B, $0D, $0F, $0A, $0C, $0E, $0F

; ============================================================================
; Permanent Parallax Mixed-Case 1x1 Sub-Scroller (Row 23, dead-test-c64-lc!)
; ============================================================================
update_rev_scroll:
    lda scroll_paused
    bne ur_done

    lda rev_x
    sec
    sbc #$01
    bpl ur_ok
    clc
    adc #$08
    sta rev_x

    ldx #$00
ur_shift:
    lda ROW23 + 1,x
    sta ROW23,x
    inx
    cpx #$27
    bcc ur_shift

ur_fetch:
    ldy #$00
    lda (rev_ptr_lo),y
    cmp #$FF
    bne ur_got
    lda #<scroll_sub_lc_text
    sta rev_ptr_lo
    lda #>scroll_sub_lc_text
    sta rev_ptr_hi
    jmp ur_fetch

ur_got:
    sta ROW23 + 39
    inc rev_ptr_lo
    bne ur_ok2
    inc rev_ptr_hi
    jmp ur_ok2

ur_ok:
    sta rev_x
ur_ok2:
    lda rev_x
    ora #$C0
    sta rev_x_reg

    ldx #$27
ur_col:
    txa
    sec
    sbc wash_phase
    lsr
    lsr
    and #$03
    tay
    lda rev_pal4,y
    sta COL23,x
    dex
    bpl ur_col
ur_done:
    rts

rev_pal4:
    !byte $0E, $03, $01, $03

; ============================================================================
; Theme Palette Sync & Sequencer / Keyboard Input (1-6, Space, L, T/F3, F1)
; ============================================================================
apply_theme_palette:
    lda theme_idx
    asl
    asl
    asl
    tax
    ldy #$00
atp_cp:
    lda themes_horizon,x
    sta horizon_pal_tab,y
    inx
    iny
    cpy #$07
    bcc atp_cp
    rts

horizon_pal_tab:
    !byte $09, $08, $0A, $07, $01, $07, $08

themes_horizon:
    !byte $09, $08, $0A, $07, $01, $07, $08, $00
    !byte $06, $04, $0E, $03, $01, $03, $04, $00
    !byte $0B, $06, $0E, $0F, $01, $03, $06, $00
    !byte $02, $04, $0A, $07, $01, $0A, $04, $00

check_input:
    lda flash_timer
    beq ci_nf
    dec flash_timer
ci_nf:
    inc frame_lo
    bne ci_tmr
    inc frame_hi

ci_tmr:
    lda scroll_paused
    bne ci_keys

    inc part_timer_lo
    bne ci_midlogo
    inc part_timer_hi

ci_midlogo:
    ; Halfway through Part 1 (idx 0 -> Logo #6) & Part 3 (idx 2 -> Logo #7), swap in Logos 7 & 8!
    lda logo_swapped
    bne ci_chk_end
    lda part_timer_hi
    cmp #$01
    bne ci_chk_end
    lda part_timer_lo
    cmp #$10
    bcc ci_chk_end
    lda current_part
    beq ci_swap_l6
    cmp #$02
    beq ci_swap_l7
    jmp ci_chk_end
ci_swap_l6:
    inc logo_swapped
    lda #$02
    sta flash_timer
    lda #$06
    jsr install_logo
    jmp ci_chk_end
ci_swap_l7:
    inc logo_swapped
    lda #$02
    sta flash_timer
    lda #$07
    jsr install_logo

ci_chk_end:
    ; Auto-advance every 544 frames (~10.9 seconds)
    lda part_timer_hi
    cmp #$02
    bcc ci_keys
    lda part_timer_lo
    cmp #$20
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
    bne ci_no_tkey
    jmp ci_trig_theme
ci_no_tkey:

    ; Row 5 ($DF): 'L' (bit 2 = $04 -> Cycle all 8 Logos!)
    lda #$DF
    sta $dc00
    lda $dc01
    and #$04
    beq ci_trig_logo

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

    ; Joystick Port 2 Fire
    lda #$FF
    sta $dc00
    lda $dc00
    and #$10
    beq ci_trig_next

    lda #$00
    sta key_lock
    rts

ci_trig_next:
    lda key_lock
    bne ci_ret
    inc key_lock
    lda #$00
    sta part_timer_lo
    sta part_timer_hi
    jmp advance_part

ci_trig_p0: lda #$00
    jmp ci_set_p
ci_trig_p1: lda #$01
    jmp ci_set_p
ci_trig_p2: lda #$02
    jmp ci_set_p
ci_trig_p3: lda #$03
    jmp ci_set_p
ci_trig_p4: lda #$04
    jmp ci_set_p
ci_trig_p5: lda #$05

ci_set_p:
    ldx key_lock
    bne ci_ret
    inc key_lock
    sta current_part
    lda #$00
    sta part_timer_lo
    sta part_timer_hi
    jmp setup_part

ci_trig_logo:
    lda key_lock
    bne ci_ret
    inc key_lock
    lda #$02
    sta flash_timer
    lda #$01
    sta logo_swapped
    lda current_logo
    clc
    adc #$01
    jmp install_logo

ci_trig_theme:
    lda key_lock
    bne ci_ret
    inc key_lock
    lda theme_idx
    clc
    adc #$01
    and #$03
    sta theme_idx
    lda #$02
    sta flash_timer
    jmp apply_theme_palette

ci_trig_pause:
    lda key_lock
    bne ci_ret
    inc key_lock
    lda scroll_paused
    eor #$01
    sta scroll_paused
ci_ret:
    rts

advance_part:
    lda current_part
    clc
    adc #$01
    cmp #$06
    bcc ap_ok
    lda #$00
ap_ok:
    sta current_part
    jmp setup_part
