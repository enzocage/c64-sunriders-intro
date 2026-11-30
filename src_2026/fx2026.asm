; ============================================================================
; 2026 C64 Demoscene FX Suite (6 Distinct Engines)
; ============================================================================

vp_scr_lo:
    !byte ROW9 & $FF, ROW10 & $FF, ROW11 & $FF, ROW12 & $FF, ROW13 & $FF, ROW14 & $FF, ROW15 & $FF, ROW16 & $FF, ROW17 & $FF
vp_scr_hi:
    !byte ROW9 >> 8, ROW10 >> 8, ROW11 >> 8, ROW12 >> 8, ROW13 >> 8, ROW14 >> 8, ROW15 >> 8, ROW16 >> 8, ROW17 >> 8
vp_col_lo:
    !byte COL9 & $FF, COL10 & $FF, COL11 & $FF, COL12 & $FF, COL13 & $FF, COL14 & $FF, COL15 & $FF, COL16 & $FF, COL17 & $FF
vp_col_hi:
    !byte COL9 >> 8, COL10 >> 8, COL11 >> 8, COL12 >> 8, COL13 >> 8, COL14 >> 8, COL15 >> 8, COL16 >> 8, COL17 >> 8

bit_mask3d:
    !byte $01, $02, $04, $08, $10, $20, $40, $80

; ============================================================================
; Shared Helper: Z-Sorted Perspective 3D Vector-Balls
; Input: A = base page ($E0 = Cube, $32 = DNA Helix), X = $D01B priority mask
; ============================================================================
update_zsorted_3d:
    sta tmp3
    stx $d01b

    lda frame_lo
    and #$01
    bne uz3_same
    inc anim3d_frame
    lda anim3d_frame
    and #$3F
    sta anim3d_frame
uz3_same:
    lda anim3d_frame
    lsr
    lsr
    lsr
    lsr
    lsr
    and #$01
    sta tmp2

    lda anim3d_frame
    asl
    asl
    asl
    sta ptr_lo
    sta ptr2_lo
    sta ptr3_lo

    lda tmp3
    clc
    adc tmp2
    sta ptr_hi
    clc
    adc #$02
    sta ptr2_hi
    clc
    adc #$02
    sta ptr3_hi

    lda #$00
    sta tmp0
    ldy #$00
uz3_loop:
    tya
    asl
    tax
    lda (ptr_lo),y
    sta $d000,x
    lda (ptr2_lo),y
    sta $d001,x

    lda (ptr3_lo),y
    bpl uz3_no_msb
    pha
    lda tmp0
    ora bit_mask3d,y
    sta tmp0
    pla
uz3_no_msb:
    and #$7F
    sta SPR_PTRS,y
    lda sprite_colors_tab,y
    sta $d027,y
    iny
    cpy #$08
    bne uz3_loop

    lda tmp0
    sta $d010
    rts

; ============================================================================
; Shared Helper: 8 Flanking 3D Sprites (A = base sprite ptr: $68 Gyro, $78 Ring)
; ============================================================================
update_flank_sprites:
    sta tmp2
    ldx #$00
ufs_loop:
    txa
    asl
    tay
    lda flank_x_lo,x
    sta $d000,y

    txa
    asl
    asl
    asl
    clc
    adc spr_phase
    stx tmp0
    tax
    lda sin_copper_2,x
    ldx tmp0
    clc
    adc flank_y_base,x
    sta $d001,y

    txa
    clc
    adc spr_anim
    and #$07
    ora tmp2
    sta SPR_PTRS,x

    lda sprite_colors_tab,x
    sta $d027,x

    inx
    cpx #$08
    bne ufs_loop

    lda #$F0
    sta $d010
    lda #$00
    sta $d01b
    inc spr_phase
    lda frame_lo
    and #$03
    bne ufs_done
    inc spr_anim
ufs_done:
    rts

flank_x_lo:
    !byte 24, 24, 24, 24, 64, 64, 64, 64
flank_y_base:
    !byte 116, 133, 150, 167, 116, 133, 150, 167

; ============================================================================
; PART 0 (1/6): 2D Multi-Sine Color Plasma + 3D Vector-Ball Cube
; ============================================================================
fx_part0_plasma:
    lda pl_half
    eor #$01
    sta pl_half
    bne fp0_rows

    ; Advance plasma wave phases every 2nd frame
    inc pl_t1
    inc pl_t1
    dec pl_t2
    inc pl_t3
    inc pl_t3
    inc pl_t3

    ; Precompute 40-byte horizontal multi-sine buffer
    ldx #$27
fp0_xbuf:
    txa
    asl
    asl
    clc
    adc pl_t1
    tay
    lda sin_plasma,y
    sta tmp0

    txa
    asl
    asl
    asl
    sec
    sbc pl_t2
    tay
    lda sin_plasma,y
    clc
    adc tmp0
    sta plasma_x_buf,x
    dex
    bpl fp0_xbuf

fp0_rows:
    ldx pl_half             ; Start at row 0 (even) or row 1 (odd)
fp0_rloop:
    lda vp_scr_lo,x
    sta ptr_lo
    lda vp_scr_hi,x
    sta ptr_hi
    lda vp_col_lo,x
    sta ptr2_lo
    lda vp_col_hi,x
    sta ptr2_hi

    txa
    asl
    asl
    asl
    asl
    clc
    adc pl_t3
    tay
    lda sin_plasma,y
    sta tmp0                ; row Y sine component

    stx tmp2
    ldy #$27
fp0_cloop:
    lda plasma_x_buf,y
    clc
    adc tmp0
    and #$1F
    tax
    ora #$80
    sta (ptr_lo),y
    lda plasma_pal_tab,x
    sta (ptr2_lo),y
    dey
    bpl fp0_cloop

    ldx tmp2
    inx
    inx
    cpx #$09
    bcc fp0_rloop

    lda #>CUBE3D_BASE
    ldx #$00                ; Spheres gleam brightly over plasma
    jsr update_zsorted_3d
    rts

; ============================================================================
; PART 1 (2/6): Real-Time 8.8 Fixed-Point Affine Rotozoomer + 3D Gyro-Stars
; ============================================================================
fx_part1_rotozoom:
    lda roto_half
    eor #$01
    sta roto_half
    bne fpr_load

    inc roto_frame
    lda roto_frame
    and #$3F
    sta roto_frame

fpr_load:
    ldx roto_frame
    lda roto_u0_lo,x
    sta ptr3_lo             ; row_u_lo
    lda roto_u0_hi,x
    sta ptr3_hi             ; row_u_hi
    lda roto_v0_lo,x
    sta lx0                 ; row_v_lo
    lda roto_v0_hi,x
    sta lx8                 ; row_v_hi

    lda roto_dux_lo,x
    sta dux_lo
    lda roto_dux_hi,x
    sta dux_hi
    lda roto_dvx_lo,x
    sta dvx_lo
    lda roto_dvx_hi,x
    sta dvx_hi
    lda roto_duy_lo,x
    sta duy_lo
    lda roto_duy_hi,x
    sta duy_hi
    lda roto_dvy_lo,x
    sta dvy_lo
    lda roto_dvy_hi,x
    sta dvy_hi

    ldx #$00
fpr_rloop:
    stx tmp3
    txa
    and #$01
    cmp roto_half
    bne fpr_skip_row

    lda vp_scr_lo,x
    clc
    adc #$06                ; Center 28-col rotozoomer at col 6..33
    sta ptr_lo
    lda vp_scr_hi,x
    adc #$00
    sta ptr_hi

    lda vp_col_lo,x
    clc
    adc #$06
    sta ptr2_lo
    lda vp_col_hi,x
    adc #$00
    sta ptr2_hi

    lda ptr3_lo
    sta ru_lo
    lda ptr3_hi
    sta ru_hi
    lda lx0
    sta rv_lo
    lda lx8
    sta rv_hi

    ldy #$00
fpr_cloop:
    ; Step U += dux, V += dvx
    lda ru_lo
    clc
    adc dux_lo
    sta ru_lo
    lda ru_hi
    adc dux_hi
    sta ru_hi

    lda rv_lo
    clc
    adc dvx_lo
    sta rv_lo
    lda rv_hi
    adc dvx_hi
    sta rv_hi

    ; Sub-tile index ((rv_hi & 7) << 3) | (ru_hi & 7)
    and #$07
    asl
    asl
    asl
    sta tmp0
    lda ru_hi
    and #$07
    ora tmp0
    tax
    lda roto_tex_tab,x
    sta (ptr_lo),y

    ; Checkerboard parity: ((ru_hi ^ rv_hi) & $08)
    lda ru_hi
    eor rv_hi
    and #$08
    beq fpr_gold
    lda #$A1                ; Dark recessed blue tile
    sta (ptr_lo),y
    lda #$0E
    jmp fpr_setc
fpr_gold:
    lda #$07                ; Bright bevelled Solar Gold tile!
fpr_setc:
    sta (ptr2_lo),y

    iny
    cpy #$1C                ; 28 columns
    bne fpr_cloop

fpr_skip_row:
    ; Advance row start: row_u += duy, row_v += dvy
    lda ptr3_lo
    clc
    adc duy_lo
    sta ptr3_lo
    lda ptr3_hi
    adc duy_hi
    sta ptr3_hi

    lda lx0
    clc
    adc dvy_lo
    sta lx0
    lda lx8
    adc dvy_hi
    sta lx8

    ldx tmp3
    inx
    cpx #$09
    beq fpr_done_rows
    jmp fpr_rloop

fpr_done_rows:
    lda #$68                ; Gyro-star sprites
    jsr update_flank_sprites
    rts

; ============================================================================
; PART 2 (3/6): 3D Perspective Checkerboard Floor + Flying "SUNRIDER" Sky
; ============================================================================
fx_part2_floor3d:
    inc floor_z
    inc floor_z
    inc floor_sway

    ldy floor_sway
    lda sin_plasma,y
    asl
    asl
    sta tmp1                ; camera X sway

    lda #<floor_u_tab
    sta ptr3_lo
    lda #>floor_u_tab
    sta ptr3_hi

    ldx #$00                ; r = 0..5 -> viewport rows 3..8 (ROW12..ROW17)
fpf_rloop:
    stx tmp3
    lda vp_scr_lo + 3,x
    sta ptr_lo
    lda vp_scr_hi + 3,x
    sta ptr_hi

    lda floor_row_z_tab,x
    clc
    adc floor_z
    lsr
    lsr
    lsr
    and #$01
    sta tmp0                ; z_tile (0 or 1)

    lda floor_shade_tab,x
    sta tmp2                ; depth-shaded bright char ($A3..$AD)

    ldy #$27
fpf_cloop:
    lda (ptr3_lo),y
    clc
    adc tmp1
    lsr
    lsr
    lsr
    lsr
    and #$01
    eor tmp0
    beq fpf_dark
    lda tmp2
    jmp fpf_put
fpf_dark:
    lda #$A1                ; subtle dark grid dot
fpf_put:
    sta (ptr_lo),y
    dey
    bpl fpf_cloop

    lda ptr3_lo
    clc
    adc #$28
    sta ptr3_lo
    bcc fpf_nc
    inc ptr3_hi
fpf_nc:
    ldx tmp3
    inx
    cpx #$06
    bne fpf_rloop

    ; Soaring "S-U-N-R-I-D-E-R" 3D Letter Sprites in the sky!
    lda #$00
    sta tmp0
    ldx #$00
fpf_spr:
    txa
    ora #$70
    sta SPR_PTRS,x

    txa
    asl
    asl
    asl
    asl
    clc
    adc spr_phase
    tay
    lda sin_copper_2,y
    clc
    adc sky_letter_x,x
    sta tmp1
    lda sky_letter_msb,x
    adc #$00
    beq fpf_nomsb
    lda tmp0
    ora bit_mask3d,x
    sta tmp0
fpf_nomsb:
    txa
    asl
    tay
    lda tmp1
    sta $d000,y

    txa
    asl
    asl
    asl
    asl
    clc
    adc spr_phase
    tay
    lda sin_spr_y,y
    sec
    sbc #$06                ; Keep cleanly inside sky rows 9..11 (Y = 116..150)
    pha
    txa
    asl
    tay
    pla
    sta $d001,y

    lda sky_letter_cols,x
    sta $d027,x

    inx
    cpx #$08
    bne fpf_spr

    lda tmp0
    sta $d010
    lda #$00
    sta $d01b
    inc spr_phase
    inc spr_phase
    rts

sky_letter_x:
    !byte 58, 88, 118, 148, 178, 208, 238, 12
sky_letter_msb:
    !byte 0, 0, 0, 0, 0, 0, 0, 1
sky_letter_cols:
    !byte $07, $0A, $07, $01, $07, $0A, $07, $01

; ============================================================================
; PART 3 (4/6): 3D Lambert-Shaded Solid Twister + Orbiting 3D DNA Double-Helix
; ============================================================================
fx_part3_twister3d:
    inc twister_rot
    inc twister_ph
    inc twister_ph

    ldx #$00
fpt_rloop:
    stx tmp3
    ; Compute twist angle (0..63) for row r
    txa
    asl
    asl
    asl
    clc
    adc twister_ph
    tay
    lda sin_twist,y
    clc
    adc twister_rot
    and #$3F
    sta tmp0                ; 0..63

    ; 10-bit offset = tmp0 * 16: page = tmp0 >> 4 (0..3), lo = (tmp0 << 4) & $F0
    lsr
    lsr
    lsr
    lsr
    sta tmp1                ; page 0..3
    lda tmp0
    asl
    asl
    asl
    asl
    sta ptr_lo
    sta ptr2_lo

    lda #>TWISTER_CHR
    clc
    adc tmp1
    sta ptr_hi
    lda #>TWISTER_COL
    clc
    adc tmp1
    sta ptr2_hi

    ; Destination: ROW9 + r*40 + 12 (16-col centered 3D column!)
    lda vp_scr_lo,x
    clc
    adc #$0C
    sta ptr3_lo
    lda vp_scr_hi,x
    adc #$00
    sta ptr3_hi

    lda vp_col_lo,x
    clc
    adc #$0C
    sta ru_lo
    lda vp_col_hi,x
    adc #$00
    sta ru_hi

    ldy #$0F
fpt_cloop:
    lda (ptr_lo),y
    sta (ptr3_lo),y
    lda (ptr2_lo),y
    sta (ru_lo),y
    dey
    bpl fpt_cloop

    ldx tmp3
    inx
    cpx #$09
    bne fpt_rloop

    ; 3D DNA Double-Helix weaving IN FRONT OF and BEHIND the 3D Solid Twister!
    lda #>HELIX3D_BASE
    ldx #$F0                ; Nearest 4 in front, farthest 4 behind twister!
    jsr update_zsorted_3d
    rts

; ============================================================================
; PART 4 (5/6): Elysium "The Lab" - 3D Crystal + Live SID Spectrum & Hex Telemetry
; ============================================================================
fx_part4_the_lab:
    ; 1. Erase dirty 3D crystal cells
    ldx dirty_cnt
    beq flb_cleared
    dex
flb_clr:
    lda dirty_lo,x
    sta ptr_lo
    lda dirty_hi,x
    sta ptr_hi
    ldy #$00
    lda #$20
    sta (ptr_lo),y
    dex
    bpl flb_clr
    lda #$00
    sta dirty_cnt
flb_cleared:

    lda frame_lo
    and #$01
    bne flb_calc
    inc wire_frame
    lda wire_frame
    and #$3F
    sta wire_frame

flb_calc:
    lda wire_frame
    asl
    sta tmp0
    asl
    sta tmp1
    lda #$00
    rol
    sta tmp2
    lda tmp0
    clc
    adc tmp1
    sta tmp0
    lda tmp2
    adc #$00
    sta tmp1

    lda #<wire3d_x_tab
    clc
    adc tmp0
    sta ptr_lo
    lda #>wire3d_x_tab
    adc tmp1
    sta ptr_hi

    lda #<wire3d_y_tab
    clc
    adc tmp0
    sta ptr2_lo
    lda #>wire3d_y_tab
    adc tmp1
    sta ptr2_hi

    ldy #$05
flb_ldv:
    lda (ptr_lo),y
    sta vx_cur,y
    lda (ptr2_lo),y
    sta vy_cur,y
    dey
    bpl flb_ldv

    ldx #$00
    stx tmp3
flb_eloop:
    ldx tmp3
    lda octa_edge_col,x
    sta line_col
    ldy octa_edge_a,x
    lda vx_cur,y
    sta lx0
    lda vy_cur,y
    sta ly0
    ldy octa_edge_b,x
    lda vx_cur,y
    sta lx8
    lda vy_cur,y
    sta ly8

    lda lx0
    clc
    adc lx8
    ror
    sta lx4
    lda ly0
    clc
    adc ly8
    ror
    sta ly4

    lda lx0
    clc
    adc lx4
    ror
    sta lx2
    lda ly0
    clc
    adc ly4
    ror
    sta ly2

    lda lx4
    clc
    adc lx8
    ror
    sta lx6
    lda ly4
    clc
    adc ly8
    ror
    sta ly6

    ldx lx0
    ldy ly0
    jsr plot_subpixel
    ldx lx2
    ldy ly2
    jsr plot_subpixel
    ldx lx4
    ldy ly4
    jsr plot_subpixel
    ldx lx6
    ldy ly6
    jsr plot_subpixel
    ldx lx8
    ldy ly8
    jsr plot_subpixel

    ldx ly0
    ldy lx2
    sty seg_bx
    lda ly2
    sta seg_by
    lda lx0
    jsr plot_quarter_seg

    ldx ly2
    ldy lx4
    sty seg_bx
    lda ly4
    sta seg_by
    lda lx2
    jsr plot_quarter_seg

    ldx ly4
    ldy lx6
    sty seg_bx
    lda ly6
    sta seg_by
    lda lx4
    jsr plot_quarter_seg

    ldx ly6
    ldy lx8
    sty seg_bx
    lda ly8
    sta seg_by
    lda lx6
    jsr plot_quarter_seg

    inc tmp3
    lda tmp3
    cmp #$0C
    beq flb_telemetry
    jmp flb_eloop

flb_telemetry:
    ; Left Panel (Cols 3..7, Rows 11..15): 3 Vertical Lab Spectrum Bars
    lda vu_val1
    ldy #$03
    jsr draw_vert_bar
    lda vu_val2
    ldy #$05
    jsr draw_vert_bar
    lda vu_val3
    ldy #$07
    jsr draw_vert_bar

    ; Right Panel (Cols 31..35, Rows 11, 13, 15): Live SID Hex Frequency Readout!
    lda SID_V1_HI
    ldx #$00
    jsr draw_hex_row
    lda SID_V2_HI
    ldx #$50
    jsr draw_hex_row
    lda SID_V3_HI
    ldx #$A0
    jsr draw_hex_row

    ; 8 Spinning 3D Torus-Ring Sprites ($78..$7F) on outer edges (cols 0..2 & 37..39)
    lda #$78
    jsr update_flank_sprites
    rts

; Draw vertical 5-row lab bar at col Y (1, 3, 5) from level A (0..8)
draw_vert_bar:
    lsr                     ; 0..4
    sta tmp0
    ldx #$00                ; row 0..4 (top ROW11 to bottom ROW15)
dvb_vloop:
    lda #$04
    sec
    sbc tmp0                ; threshold row
    sta tmp1
    cpx tmp1
    bcc dvb_empty
    lda #$68                ; full LED block
    jmp dvb_vput
dvb_empty:
    lda #$61                ; thin baseline tick
dvb_vput:
    pha
    lda vp_scr_lo + 2,x
    sta ptr_lo
    lda vp_scr_hi + 2,x
    sta ptr_hi
    pla
    sta (ptr_lo),y
    inx
    cpx #$05
    bne dvb_vloop
    rts

; Draw hex byte A at ROW11 + 34 + X
draw_hex_row:
    pha
    lsr
    lsr
    lsr
    lsr
    tay
    lda hex_glyphs,y
    sta ROW11 + 34,x
    pla
    and #$0F
    tay
    lda hex_glyphs,y
    sta ROW11 + 35,x
    rts

plot_quarter_seg:
    sta seg_ax
    stx seg_ay
    clc
    adc seg_bx
    ror
    sta seg_mx
    txa
    clc
    adc seg_by
    ror
    sta seg_my

    ldx seg_mx
    ldy seg_my
    jsr plot_subpixel

    lda seg_ax
    clc
    adc seg_mx
    ror
    tax
    lda seg_ay
    clc
    adc seg_my
    ror
    tay
    jsr plot_subpixel

    lda seg_mx
    clc
    adc seg_bx
    ror
    tax
    lda seg_my
    clc
    adc seg_by
    ror
    tay
    jsr plot_subpixel
    rts

plot_subpixel:
    tya
    lsr
    tay
    lda #$00
    rol
    asl
    sta tmp0
    txa
    lsr
    sta tmp1
    lda #$00
    rol
    ora tmp0
    tax
    lda quad_bits,x
    sta tmp2

    lda wf_row_lo,y
    sta ptr_lo
    lda wf_row_hi,y
    sta ptr_hi
    lda wf_col_lo,y
    sta ptr2_lo
    lda wf_col_hi,y
    sta ptr2_hi

    ldy tmp1
    lda (ptr_lo),y
    cmp #$20
    bne ps_merge
    ldx dirty_cnt
    cpx #$7C
    bcs ps_first
    lda ptr_lo
    clc
    adc tmp1
    sta dirty_lo,x
    lda ptr_hi
    adc #$00
    sta dirty_hi,x
    inc dirty_cnt
ps_first:
    lda #$70
ps_merge:
    ora tmp2
    sta (ptr_lo),y
    lda line_col
    sta (ptr2_lo),y
    rts

quad_bits: !byte $01, $02, $04, $08
vx_cur:    !fill 6, 0
vy_cur:    !fill 6, 0
seg_ax:    !byte 0
seg_ay:    !byte 0
seg_bx:    !byte 0
seg_by:    !byte 0
seg_mx:    !byte 0
seg_my:    !byte 0

; ============================================================================
; PART 5 (6/6): 3D Vortex Hyperspace + Framed 2026 Scene Champions Plaque
; ============================================================================
fx_part5_vortex_greets:
    dec tunnel_z
    lda frame_lo
    and #$01
    bne fp5_top
    inc tunnel_twist

fp5_top:
    ; Top 3 rows of 3D Vortex (Rows 9..11 = 120 cells)
    ldx #$00
fp5_tloop:
    lda tunnel_v_tab,x
    clc
    adc tunnel_z
    sta tmp0
    lda tunnel_u_tab,x
    clc
    adc tunnel_twist
    eor tmp0
    and #$1F
    ora #$80
    sta ROW9,x
    inx
    cpx #$78
    bne fp5_tloop

    ; Bottom 3 rows of 3D Vortex (Rows 15..17 = 120 cells at offset 240)
    ldx #$00
fp5_bloop:
    lda tunnel_v_tab + 240,x
    clc
    adc tunnel_z
    sta tmp0
    lda tunnel_u_tab + 240,x
    clc
    adc tunnel_twist
    eor tmp0
    and #$1F
    ora #$80
    sta ROW15,x
    inx
    cpx #$78
    bne fp5_bloop

    ; Typewriter-wipe 2026 Scene Champions Plaque on Rows 12 & 13!
    lda greets_col
    cmp #$28
    bcs fp5_hold

    ldx greets_idx
    lda greets_off6_tab,x
    clc
    adc greets_col
    tay
    ldx greets_col
    lda greets_top_tab,y
    sta ROW12,x
    lda greets_bot_tab,y
    sta ROW13,x
    inc greets_col
    jmp fp5_spr

fp5_hold:
    inc greets_tick
    lda greets_tick
    cmp #$88
    bcc fp5_spr
    lda #$00
    sta greets_tick
    sta greets_col
    inc greets_idx
    lda greets_idx
    and #$03
    sta greets_idx

fp5_spr:
    lda #$78                ; 3D Torus-Rings flanking the Vortex!
    jsr update_flank_sprites
    rts

greets_off6_tab:
    !byte 0, 40, 80, 120
