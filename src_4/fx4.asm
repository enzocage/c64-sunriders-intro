; ============================================================================
; 6-Part Real-Time Effect Engines for Sunriders Demo #4 ("COOL TIMES OVERDRIVE")
; 0: Part 1 - Big Extra 4x4 (32px) Bevel Scrollline + Plasma Rails + 8 Orbs
; 1: Part 2 - Moving Scanline & Louver Color Bars with Continuous Color Cycle
; 2: Part 3 - 360-Degree Rotating Color Patterns in Checkerboard Format
; 3: Part 4 - Ballblazer C64 3D Rotating Perspective Checkerboard + Rotofoils
; 4: Part 5 - Hotline C64 Gigantic 64px (8x8 Chars) Chrome Mega-Scroller
; 5: Part 6 - 3D Starfield Warp Zoom with Growing Colored Close-Up Stars
; ============================================================================

run_active_part:
    lda current_part
    beq go_fx0
    cmp #$01
    beq go_fx1
    cmp #$02
    beq go_fx2
    cmp #$03
    beq go_fx3
    cmp #$04
    beq go_fx4
    jmp fx_part5
go_fx0: jmp fx_part0
go_fx1: jmp fx_part1
go_fx2: jmp fx_part2
go_fx3: jmp fx_part3
go_fx4: jmp fx_part4

; --- Fast Signed 8x8 -> 16-bit Multiply Helper: (signed tmp0 * unsigned tmp1) -> A(hi):tmp2(lo) ---
; Uses shift-add on |tmp0| * tmp1, then negates 16-bit result if tmp0 < 0.
smul8_u8:
    lda #$00
    sta tmp2                ; product lo
    sta tmp3                ; sign flag
    lda tmp0
    bpl sm_pos
    eor #$FF
    clc
    adc #$01
    sta tmp0
    inc tmp3
sm_pos:
    lda #$00                ; product hi
    ldy #$08
sm_loop:
    lsr tmp0
    bcc sm_noadd
    clc
    adc tmp1
sm_noadd:
    ror
    ror tmp2
    dey
    bne sm_loop
    sta tmp4                ; product hi
    lda tmp3
    beq sm_done
    lda #$00
    sec
    sbc tmp2
    sta tmp2
    lda #$00
    sbc tmp4
    sta tmp4
sm_done:
    lda tmp4
    rts

; ============================================================================
; PART 1 (idx 0): Big Extra 4x4 (32px) Bevel Scrollline + Rails + 8 3D Orbs
; ============================================================================
fx_part0:
    lda scroll_paused
    beq p0_go_sc
    jmp p0_after_sc
p0_go_sc:

    ; Smooth 3 px/frame hardware fine-scroll on Rows 12..15
    lda p1_x
    sec
    sbc #$03
    bmi p0_x_wrap
    jmp p0_x_ok
p0_x_wrap:
    clc
    adc #$08
    sta p1_x
    ora #$D0
    sta p1_scroll_reg

    ; Shift Rows 12..15 left by 1 char column
    ldx #$00
p0_shift:
    lda ROW12 + 1,x
    sta ROW12,x
    lda ROW13 + 1,x
    sta ROW13,x
    lda ROW14 + 1,x
    sta ROW14,x
    lda ROW15 + 1,x
    sta ROW15,x
    inx
    cpx #$27
    bcc p0_shift

    ; Fetch current char index from part1_extra_text
p0_fetch:
    ldy #$00
    lda (p1_ptr_lo),y
    cmp #$FF
    bne p0_got_ch
    lda #<part1_extra_text
    sta p1_ptr_lo
    lda #>part1_extra_text
    sta p1_ptr_hi
    jmp p0_fetch

p0_got_ch:
    ; Addr = BIG4X5_TAB + char_idx * 20 + p1_col_step * 4
    sta tmp0
    lda #$00
    sta ptr0_hi
    lda tmp0
    asl
    rol ptr0_hi
    asl
    rol ptr0_hi             ; * 4
    sta tmp1
    ldx ptr0_hi
    stx tmp2                ; tmp2:tmp1 = char * 4
    asl
    rol ptr0_hi
    asl
    rol ptr0_hi             ; * 16
    clc
    adc tmp1
    sta ptr0_lo
    lda ptr0_hi
    adc tmp2                ; * 20
    clc
    adc #>BIG4X5_TAB
    sta ptr0_hi

    lda p1_col_step
    asl
    asl                   ; col_step * 4
    tay
    lda (ptr0_lo),y
    sta ROW12 + 39
    iny
    lda (ptr0_lo),y
    sta ROW13 + 39
    iny
    lda (ptr0_lo),y
    sta ROW14 + 39
    iny
    lda (ptr0_lo),y
    sta ROW15 + 39

    inc p1_col_step
    lda p1_col_step
    cmp #$05
    bcc p0_after_sc
    lda #$00
    sta p1_col_step
    inc p1_ptr_lo
    bne p0_after_sc
    inc p1_ptr_hi
    jmp p0_after_sc

p0_x_ok:
    sta p1_x
    ora #$D0
    sta p1_scroll_reg

p0_after_sc:
    ; Shimmering Multicolor Face Wash across Rows 12..15 + Animated Plasma Rails on Row 10 & Row 17
    ldx #$27
p0_cwash:
    txa
    clc
    adc wash_phase
    lsr
    and #$07
    tay
    lda p0_mc_pal,y
    sta COL12,x
    iny
    tya
    and #$07
    tay
    lda p0_mc_pal,y
    sta COL13,x
    sta COL14,x
    iny
    tya
    and #$07
    tay
    lda p0_mc_pal,y
    sta COL15,x

    ; Animated Bayer-dither wave on Row 10 & Row 17
    txa
    asl
    asl
    clc
    adc frame_lo
    tay
    lda sin256,y
    lsr
    lsr
    lsr
    lsr
    ora #$80
    sta ROW10,x
    eor #$0F
    sta ROW17,x

    txa
    clc
    adc wash_phase
    and #$07
    tay
    lda p0_rail_pal,y
    sta COL10,x
    lda p0_rail_pal + 8,y
    sta COL17,x
    dex
    bpl p0_cwash

    ; 8 Orbiting 3D Lissajous Chrome-Orb Sprites ($D01B = $F0: 4 in front, 4 behind!)
    jmp update_lissajous_orbs

p0_mc_pal:
    !byte $0F, $0B, $0D, $0F, $0A, $0C, $0E, $0F
p0_rail_pal:
    !byte $09, $08, $0A, $07, $01, $07, $0A, $08
    !byte $06, $0E, $03, $0D, $01, $0D, $03, $0E

; ============================================================================
; PART 2 (idx 1): Moving Color Bars with Continuous Color Cycle
; ============================================================================
fx_part1:
    inc p2_phase
    inc p2_phase
    lda frame_lo
    and #$01
    bne p1_nocyc
    inc p2_cycle
p1_nocyc:

    ; 1. Clear 82-scanline raster bar buffer
    lda #$00
    ldx #$51
p1_clrbuf:
    sta p2_scan_buf,x
    dex
    bpl p1_clrbuf

    ; 2. Stamp 6 intertwined sine-moving 10-line Copper Bars with Live Color Cycle!
    ldx #$00
p1_bar_outer:
    stx tmp0                ; bar index 0..5
    txa
    asl
    asl
    asl
    asl
    asl                   ; * 32 phase spacing
    clc
    adc p2_phase
    tay
    lda sin256,y            ; 0..255
    lsr
    lsr                   ; 0..63
    clc
    adc #$04                ; 4..67 (fits inside 0..81 with 10-line height!)
    sta tmp1                ; bar start scanline

    ; Base color-cycle index for this bar = p2_cycle + bar*10
    lda tmp0
    asl
    asl
    asl
    clc
    adc p2_cycle
    sta tmp2

    ldy #$00
p1_bar_inner:
    tya
    clc
    adc tmp1
    tax                     ; scanline offset 0..77
    cpy #$04
    beq p1_bar_core
    cpy #$05
    beq p1_bar_core
    tya
    clc
    adc tmp2
    and #$3F
    sty tmp3
    tay
    lda color_cycle64,y
    ldy tmp3
    jmp p1_bar_write
p1_bar_core:
    lda #$01                ; Blazing white specular center core!
p1_bar_write:
    sta p2_scan_buf,x
    iny
    cpy #$0A
    bcc p1_bar_inner

    ldx tmp0
    inx
    cpx #$06
    bcc p1_bar_outer

    ; 3. Animate Foreground Diagonal Louver Ribbons + Horizontal Color-Cycle Columns!
    lda p2_phase
    lsr
    and #$07
    ora #$90
    sta tmp4                ; top diagonal ribbon glyph ($90..$97)
    lda p2_phase
    lsr
    eor #$07
    and #$07
    ora #$98
    sta tmp5                ; bottom counter-diagonal ribbon glyph ($98..$9F)

    ldx #$27
p1_fg_cols:
    lda tmp4
    sta ROW9,x
    sta ROW10,x
    sta ROW11,x
    sta ROW12,x
    sta ROW13,x
    lda tmp5
    sta ROW15,x
    sta ROW16,x
    sta ROW17,x
    sta ROW18,x
    sta ROW19,x

    txa
    clc
    adc p2_cycle
    and #$3F
    tay
    lda color_cycle64,y
    sta COL9,x
    sta COL10,x
    sta COL11,x
    sta COL12,x
    sta COL13,x
    tya
    clc
    adc #$10
    and #$3F
    tay
    lda color_cycle64,y
    sta COL15,x
    sta COL16,x
    sta COL17,x
    sta COL18,x
    sta COL19,x
    dex
    bpl p1_fg_cols

    ; Update 8 Orbiting Chrome Sprites with live color-cycling sprite colors!
    jsr update_lissajous_orbs
    ldx #$07
p1_spr_cyc:
    txa
    asl
    asl
    clc
    adc p2_cycle
    and #$3F
    tay
    lda color_cycle64,y
    sta $d027,x
    dex
    bpl p1_spr_cyc
    rts

; ============================================================================
; PART 3 (idx 2): 360-Degree Rotating Color Patterns in Checkerboard Format
; ============================================================================
fx_part2:
    inc p3_pass
    lda p3_pass
    cmp #$03
    bcc p2_pass_ok
    lda #$00
    sta p3_pass
    ; Advance rotation, zoom, and color-pattern wave every 3rd frame
    inc p3_angle
    inc p3_angle
    inc p3_zoom
    inc p3_zoom
    lda frame_lo
    and #$03
    bne p2_pass_ok
    inc p3_pat_tick

p2_pass_ok:
    ; Compute 8.8 signed du = cos(angle)*scale, dv = sin(angle)*scale (scale in 10..17 -> ~46px squares!)
    ldx p3_zoom
    lda sin256,x
    lsr
    lsr
    lsr
    lsr
    lsr                     ; 0..7
    clc
    adc #$0A                ; scale in 10..17
    sta tmp1                ; unsigned scale

    ldx p3_angle
    lda scos256,x
    sta tmp0
    jsr smul8_u8            ; A:tmp2 = cos * scale (-1904..+1904)
    sta du_hi
    lda tmp2
    sta du_lo

    ldx p3_angle
    lda ssin256,x
    sta tmp0
    jsr smul8_u8            ; A:tmp2 = sin * scale (-1904..+1904)
    sta dv_hi
    lda tmp2
    sta dv_lo

    ; Row step perpendicular to column step (1:1 square 8x8 C64 cells!): dU_row = -dv, dV_row = +du
    lda #$00
    sec
    sbc dv_lo
    sta du2_lo
    lda #$00
    sbc dv_hi
    sta du2_hi

    lda du_lo
    sta dv2_lo
    lda du_hi
    sta dv2_hi

    ; Center pivot at (col=20, row=5): u_origin = -(20*du + 5*du2), v_origin = -(20*dv + 5*dv2)
    ; Fast multiply by 20 = *16 + *4; by 5 = *4 + *1
    lda du_lo
    sta tmp0
    lda du_hi
    sta tmp1
    asl tmp0
    rol tmp1
    asl tmp0
    rol tmp1                ; *4
    lda tmp0
    sta tmp2
    lda tmp1
    sta tmp3
    asl tmp0
    rol tmp1
    asl tmp0
    rol tmp1                ; *16
    lda tmp0
    clc
    adc tmp2
    sta u_lo
    lda tmp1
    adc tmp3
    sta u_hi                ; 20*du

    lda #$80
    sec
    sbc u_lo
    sta u_lo
    lda #$80
    sbc u_hi
    sta u_hi

    lda dv_lo
    sta tmp0
    lda dv_hi
    sta tmp1
    asl tmp0
    rol tmp1
    asl tmp0
    rol tmp1
    lda tmp0
    sta tmp2
    lda tmp1
    sta tmp3
    asl tmp0
    rol tmp1
    asl tmp0
    rol tmp1
    lda tmp0
    clc
    adc tmp2
    sta v_lo
    lda tmp1
    adc tmp3
    sta v_hi                ; 20*dv

    lda #$80
    sec
    sbc v_lo
    sta v_lo
    lda #$80
    sbc v_hi
    sta v_hi

    ; Subtract 5 * row_step so vertical pivot is centered at Row 14 (row=5)
    ldx #$05
p2_sub5:
    lda u_lo
    sec
    sbc du2_lo
    sta u_lo
    lda u_hi
    sbc du2_hi
    sta u_hi
    lda v_lo
    sec
    sbc dv2_lo
    sta v_lo
    lda v_hi
    sbc dv2_hi
    sta v_hi
    dex
    bne p2_sub5

    ; Interleave 3 passes (0: rows 0,3,6,9; 1: rows 1,4,7,10; 2: rows 2,5,8) for locked 50 FPS!
    ldx p3_pass
    beq p2_pass_ready
p2_adv_pass:
    lda u_lo
    clc
    adc du2_lo
    sta u_lo
    lda u_hi
    adc du2_hi
    sta u_hi
    lda v_lo
    clc
    adc dv2_lo
    sta v_lo
    lda v_hi
    adc dv2_hi
    sta v_hi
    dex
    bne p2_adv_pass
p2_pass_ready:
    ldx p3_pass

p2_row_loop:
    stx tmp6                ; row 0..10
    lda vp_scr_lo,x
    sta ptr0_lo
    sta ptr1_lo
    lda vp_scr_hi,x
    sta ptr0_hi
    lda vp_col_hi,x
    sta ptr1_hi

    ; Top sub-row (u, v) in tmp0:tmp1 / tmp2:tmp3
    ; Bottom sub-row (u + du2/2, v + dv2/2) in u2_lo:u2_hi / v2_lo:v2_hi!
    lda u_lo
    sta tmp0
    lda u_hi
    sta tmp1
    lda v_lo
    sta tmp2
    lda v_hi
    sta tmp3

    lda du2_hi
    cmp #$80
    ror
    sta tmp5
    lda du2_lo
    ror
    clc
    adc u_lo
    sta u2_lo
    lda u_hi
    adc tmp5
    sta u2_hi

    lda dv2_hi
    cmp #$80
    ror
    sta tmp5
    lda dv2_lo
    ror
    clc
    adc v_lo
    sta v2_lo
    lda v_hi
    adc tmp5
    sta v2_hi

    ; Half horizontal step (du/2, dv/2) in du2_lo? Keep du2/dv2 intact: compute half-step into tmp4/tmp5?
    ; Even simpler: du is full char step, so half-char step is (du >> 1, dv >> 1) stored in ptr2_lo:hi / ptr3_lo:hi!
    lda du_hi
    cmp #$80
    ror
    sta ptr2_hi
    lda du_lo
    ror
    sta ptr2_lo

    lda dv_hi
    cmp #$80
    ror
    sta ptr3_hi
    lda dv_lo
    ror
    sta ptr3_lo

    ldy #$00
p2_col_loop:
    ; Build crisp 80x22 2x2 Quadrant Subpixel Checkerboard ($70..$7F)!
    lda #$70
    sta tmp4

    ; TL subpixel (46x46 px bold rotating checkerboard squares: bit 5 = $20!)
    lda tmp1
    eor tmp3
    and #$20
    beq p2_no_tl
    inc tmp4
p2_no_tl:
    lda tmp0
    clc
    adc ptr2_lo
    sta tmp0
    lda tmp1
    adc ptr2_hi
    sta tmp1
    lda tmp2
    clc
    adc ptr3_lo
    sta tmp2
    lda tmp3
    adc ptr3_hi
    sta tmp3

    ; TR subpixel
    lda tmp1
    eor tmp3
    and #$20
    beq p2_no_tr
    lda tmp4
    ora #$02
    sta tmp4
p2_no_tr:
    lda tmp0
    clc
    adc ptr2_lo
    sta tmp0
    lda tmp1
    adc ptr2_hi
    sta tmp1
    lda tmp2
    clc
    adc ptr3_lo
    sta tmp2
    lda tmp3
    adc ptr3_hi
    sta tmp3

    ; BL subpixel
    lda u2_hi
    eor v2_hi
    and #$20
    beq p2_no_bl
    lda tmp4
    ora #$04
    sta tmp4
p2_no_bl:
    lda u2_lo
    clc
    adc ptr2_lo
    sta u2_lo
    lda u2_hi
    adc ptr2_hi
    sta u2_hi
    lda v2_lo
    clc
    adc ptr3_lo
    sta v2_lo
    lda v2_hi
    adc ptr3_hi
    sta v2_hi

    ; BR subpixel
    lda u2_hi
    eor v2_hi
    and #$20
    beq p2_no_br
    lda tmp4
    ora #$08
    sta tmp4
p2_no_br:
    lda u2_lo
    clc
    adc ptr2_lo
    sta u2_lo
    lda u2_hi
    adc ptr2_hi
    sta u2_hi
    lda v2_lo
    clc
    adc ptr3_lo
    sta v2_lo
    lda v2_hi
    adc ptr3_hi
    sta v2_hi

    lda tmp4
    sta (ptr0_lo),y

    ; Swirling Rainbow Color Pattern per Rotating Checkerboard Square ((u_hi>>5) + (v_hi>>5))!
    lda tmp1
    lsr
    lsr
    lsr
    lsr
    lsr
    sta tmp5
    lda tmp3
    lsr
    lsr
    lsr
    lsr
    lsr
    clc
    adc tmp5
    adc p3_pat_tick
    and #$0F
    tax
    lda chk_pat_pal16,x
    sta (ptr1_lo),y

    iny
    cpy #$28
    beq p2_row_done
    jmp p2_col_loop
p2_row_done:

    ; Step 3 rows down for 3-way interleaved pass
    ldx #$03
p2_step2r:
    lda u_lo
    clc
    adc du2_lo
    sta u_lo
    lda u_hi
    adc du2_hi
    sta u_hi
    lda v_lo
    clc
    adc dv2_lo
    sta v_lo
    lda v_hi
    adc dv2_hi
    sta v_hi
    dex
    bne p2_step2r

    lda tmp6
    clc
    adc #$03
    tax
    cpx #$0B
    bcs p2_done
    jmp p2_row_loop

p2_done:
    jmp update_side_diamonds

p2_shadow_pal:
    !byte $06, $0B, $09, $06

; ============================================================================
; PART 4 (idx 3): Ballblazer C64 3D Rotating Perspective Checkerboard
; ============================================================================
fx_part3:
    lda frame_lo
    and #$01
    bne p3_render_pass

    ; Smoothly rotate camera yaw (0..63) & glide forward over the 3D grid!
    lda frame_lo
    and #$03
    bne p3_move_cam
    inc bb_angle
    lda bb_angle
    and #$3F
    sta bb_angle

p3_move_cam:
    ; Advance camera forward along heading: cam_x += sin, cam_z += cos
    lda bb_angle
    asl
    asl                   ; 0..252
    tax
    lda ssin256,x
    sta tmp0
    lda #$00
    ldy tmp0
    bpl p3_sx_pos
    lda #$FF
p3_sx_pos:
    sta tmp1
    asl tmp0
    rol tmp1
    lda bb_cam_x_lo
    clc
    adc tmp0
    sta bb_cam_x_lo
    lda bb_cam_x_hi
    adc tmp1
    sta bb_cam_x_hi

    lda scos256,x
    sta tmp0
    lda #$00
    ldy tmp0
    bpl p3_cz_pos
    lda #$FF
p3_cz_pos:
    sta tmp1
    asl tmp0
    rol tmp1
    lda bb_cam_z_lo
    clc
    adc tmp0
    sta bb_cam_z_lo
    lda bb_cam_z_hi
    adc tmp1
    sta bb_cam_z_hi

p3_render_pass:
    ; Render 4 perspective rows per frame (even: 0,2,4,6; odd: 1,3,5,7) -> 50 FPS!
    lda frame_lo
    and #$01
    sta bb_row_idx

p3_floor_loop:
    ; Screen row = 12 + bb_row_idx -> vp index = 3 + bb_row_idx
    lda bb_row_idx
    clc
    adc #$03
    tax
    lda vp_scr_lo,x
    sta ptr0_lo
    lda vp_scr_hi,x
    sta ptr0_hi

    ; --- Top Sub-Row r0 = bb_row_idx * 2 ---
    ; Table index = r0 * 64 + bb_angle (10-bit offset into bb_step_lo/hi!)
    lda bb_row_idx
    asl                   ; r0 = 0..14
    jsr bb_load_ray         ; returns ray start (u_lo/hi, v_lo/hi) & step (du_lo/hi, dv_lo/hi)

    ; Save top sub-row ray into u_lo..dv_hi, then load Bottom Sub-Row r1 = r0 + 1 into u2_lo..dv2_hi!
    lda u_lo
    pha
    lda u_hi
    pha
    lda v_lo
    pha
    lda v_hi
    pha
    lda du_lo
    pha
    lda du_hi
    pha
    lda dv_lo
    pha
    lda dv_hi
    pha

    lda bb_row_idx
    asl
    clc
    adc #$01                ; r1 = r0 + 1
    jsr bb_load_ray

    lda u_lo
    sta u2_lo
    lda u_hi
    sta u2_hi
    lda v_lo
    sta v2_lo
    lda v_hi
    sta v2_hi
    lda du_lo
    sta du2_lo
    lda du_hi
    sta du2_hi
    lda dv_lo
    sta dv2_lo
    lda dv_hi
    sta dv2_hi

    pla
    sta dv_hi
    pla
    sta dv_lo
    pla
    sta du_hi
    pla
    sta du_lo
    pla
    sta v_hi
    pla
    sta v_lo
    pla
    sta u_hi
    pla
    sta u_lo

    ; Sweep 40 columns (80 perspective subcolumns!) building 2x2 quadrant char $70..$7F!
    ldy #$00
p3_col_sweep:
    lda #$70
    sta tmp0

    ; TL subpixel
    lda u_hi
    eor v_hi
    and #$08
    beq p3_skip_tl
    inc tmp0                ; +1
p3_skip_tl:
    lda u_lo
    clc
    adc du_lo
    sta u_lo
    lda u_hi
    adc du_hi
    sta u_hi
    lda v_lo
    clc
    adc dv_lo
    sta v_lo
    lda v_hi
    adc dv_hi
    sta v_hi

    ; TR subpixel
    lda u_hi
    eor v_hi
    and #$08
    beq p3_skip_tr
    lda tmp0
    ora #$02
    sta tmp0
p3_skip_tr:
    lda u_lo
    clc
    adc du_lo
    sta u_lo
    lda u_hi
    adc du_hi
    sta u_hi
    lda v_lo
    clc
    adc dv_lo
    sta v_lo
    lda v_hi
    adc dv_hi
    sta v_hi

    ; BL subpixel
    lda u2_hi
    eor v2_hi
    and #$08
    beq p3_skip_bl
    lda tmp0
    ora #$04
    sta tmp0
p3_skip_bl:
    lda u2_lo
    clc
    adc du2_lo
    sta u2_lo
    lda u2_hi
    adc du2_hi
    sta u2_hi
    lda v2_lo
    clc
    adc dv2_lo
    sta v2_lo
    lda v2_hi
    adc dv2_hi
    sta v2_hi

    ; BR subpixel
    lda u2_hi
    eor v2_hi
    and #$08
    beq p3_skip_br
    lda tmp0
    ora #$08
    sta tmp0
p3_skip_br:
    lda u2_lo
    clc
    adc du2_lo
    sta u2_lo
    lda u2_hi
    adc du2_hi
    sta u2_hi
    lda v2_lo
    clc
    adc dv2_lo
    sta v2_lo
    lda v2_hi
    adc dv2_hi
    sta v2_hi

    lda tmp0
    sta (ptr0_lo),y
    iny
    cpy #$28
    beq p3_next_floor_row
    jmp p3_col_sweep

p3_next_floor_row:
    lda bb_row_idx
    clc
    adc #$02
    sta bb_row_idx
    cmp #$08
    bcs p3_sprites
    jmp p3_floor_loop

p3_sprites:
    jmp update_ballblazer_sprites

; --- Helper: Compute Perspective Ray Start & Step for Sub-Row A (0..15) ---
; S = bb_step[r, angle], C = bb_step[r, (angle+16)&63]
; du = +C, dv = -S
; u_start = cam_x + 32*S - 40*C, v_start = cam_z + 32*C + 40*S
bb_load_ray:
    sta tmp7                ; r (0..15)
    ; Base pointer ptr2 = bb_step_lo + r*64, ptr3 = bb_step_hi + r*64
    lda #$00
    sta ptr2_hi
    lda tmp7
    lsr
    ror ptr2_hi
    lsr
    ror ptr2_hi             ; ptr2_hi(lo) = (r & 3)*64, A = r >> 2 (0..3)
    sta tmp6
    lda ptr2_hi
    clc
    adc #<bb_step_lo
    sta ptr2_lo
    lda tmp6
    adc #>bb_step_lo
    sta ptr2_hi

    lda ptr2_lo
    sec
    sbc #<bb_step_lo
    clc
    adc #<bb_step_hi
    sta ptr3_lo
    lda ptr2_hi
    sbc #>bb_step_lo
    clc
    adc #>bb_step_hi
    sta ptr3_hi

    ; Read S = step[angle] -> tmp2(lo):tmp3(hi)
    ldy bb_angle
    lda (ptr2_lo),y
    sta tmp2
    lda (ptr3_lo),y
    sta tmp3

    ; Read C = step[(angle+16)&63] -> du_lo:du_hi
    tya
    clc
    adc #$10
    and #$3F
    tay
    lda (ptr2_lo),y
    sta du_lo
    lda (ptr3_lo),y
    sta du_hi

    ; dv = -S
    lda #$00
    sec
    sbc tmp2
    sta dv_lo
    lda #$00
    sbc tmp3
    sta dv_hi

    ; Compute 32*S -> tmp4:tmp5, and 32*C -> ptr1_lo:ptr1_hi
    lda tmp2
    sta tmp4
    lda tmp3
    sta tmp5
    ldx #$05
bb_sh_s:
    asl tmp4
    rol tmp5
    dex
    bne bb_sh_s

    lda du_lo
    sta ptr1_lo
    lda du_hi
    sta ptr1_hi
    ldx #$05
bb_sh_c:
    asl ptr1_lo
    rol ptr1_hi
    dex
    bne bb_sh_c

    ; Also need 8*C (so 40*C = 32*C + 8*C) and 8*S (so 40*S = 32*S + 8*S)
    lda du_lo
    sta tmp0
    lda du_hi
    sta tmp1
    asl tmp0
    rol tmp1
    asl tmp0
    rol tmp1
    asl tmp0
    rol tmp1                ; tmp1:tmp0 = 8*C

    ; u_start = cam_x + 32*S - 32*C - 8*C
    lda bb_cam_x_lo
    clc
    adc tmp4
    sta u_lo
    lda bb_cam_x_hi
    adc tmp5
    sta u_hi

    lda u_lo
    sec
    sbc ptr1_lo
    sta u_lo
    lda u_hi
    sbc ptr1_hi
    sta u_hi

    lda u_lo
    sec
    sbc tmp0
    sta u_lo
    lda u_hi
    sbc tmp1
    sta u_hi

    ; 8*S -> tmp3:tmp2 * 8
    asl tmp2
    rol tmp3
    asl tmp2
    rol tmp3
    asl tmp2
    rol tmp3                ; tmp3:tmp2 = 8*S

    ; v_start = cam_z + 32*C + 32*S + 8*S
    lda bb_cam_z_lo
    clc
    adc ptr1_lo
    sta v_lo
    lda bb_cam_z_hi
    adc ptr1_hi
    sta v_hi

    lda v_lo
    clc
    adc tmp4
    sta v_lo
    lda v_hi
    adc tmp5
    sta v_hi

    lda v_lo
    clc
    adc tmp2
    sta v_lo
    lda v_hi
    adc tmp3
    sta v_hi
    rts

; ============================================================================
; PART 5 (idx 4): Gigantic 64px (8x8 Chars) Hotline C64 Mega-Scroller
; ============================================================================
fx_part4:
    lda scroll_paused
    beq p4_go_sc
    jmp p4_colors
p4_go_sc:

    ; Blazing fast 4 px/frame smooth Hotline hardware scroll on Rows 10..17!
    lda p5_x
    sec
    sbc #$04
    bmi p4_x_wrap
    jmp p4_x_ok
p4_x_wrap:
    clc
    adc #$08
    sta p5_x
    ora #$D0
    sta p5_scroll_reg

    ; Shift all 8 rows (ROW10..ROW17, 64px tall!) left by 1 char column
    ldx #$00
p4_shift8:
    lda ROW10 + 1,x
    sta ROW10,x
    lda ROW11 + 1,x
    sta ROW11,x
    lda ROW12 + 1,x
    sta ROW12,x
    lda ROW13 + 1,x
    sta ROW13,x
    lda ROW14 + 1,x
    sta ROW14,x
    lda ROW15 + 1,x
    sta ROW15,x
    lda ROW16 + 1,x
    sta ROW16,x
    lda ROW17 + 1,x
    sta ROW17,x
    inx
    cpx #$27
    bcc p4_shift8

    ; Fetch giant character from part5_hotline_text
p4_fetch:
    ldy #$00
    lda (p5_ptr_lo),y
    cmp #$FF
    bne p4_got_ch
    lda #<part5_hotline_text
    sta p5_ptr_lo
    lda #>part5_hotline_text
    sta p5_ptr_hi
    jmp p4_fetch

p4_got_ch:
    ; Offset = (char_idx * 8 + p5_col_step) * 8 + HOTLINE_TAB ($3400)
    sta ptr0_lo
    lda #$00
    sta ptr0_hi
    asl ptr0_lo
    rol ptr0_hi
    asl ptr0_lo
    rol ptr0_hi
    asl ptr0_lo
    rol ptr0_hi             ; char_idx * 8
    lda ptr0_lo
    clc
    adc p5_col_step
    sta ptr0_lo
    bcc p4_nc1
    inc ptr0_hi
p4_nc1:
    asl ptr0_lo
    rol ptr0_hi
    asl ptr0_lo
    rol ptr0_hi
    asl ptr0_lo
    rol ptr0_hi             ; * 64 + col_step * 8
    lda ptr0_hi
    clc
    adc #>HOTLINE_TAB
    sta ptr0_hi

    ldy #$00
    lda (ptr0_lo),y
    sta ROW10 + 39
    iny
    lda (ptr0_lo),y
    sta ROW11 + 39
    iny
    lda (ptr0_lo),y
    sta ROW12 + 39
    iny
    lda (ptr0_lo),y
    sta ROW13 + 39
    iny
    lda (ptr0_lo),y
    sta ROW14 + 39
    iny
    lda (ptr0_lo),y
    sta ROW15 + 39
    iny
    lda (ptr0_lo),y
    sta ROW16 + 39
    iny
    lda (ptr0_lo),y
    sta ROW17 + 39

    inc p5_col_step
    lda p5_col_step
    cmp #$08
    bcc p4_colors
    lda #$00
    sta p5_col_step
    inc p5_ptr_lo
    bne p4_colors
    inc p5_ptr_hi
    jmp p4_colors

p4_x_ok:
    sta p5_x
    ora #$D0
    sta p5_scroll_reg

p4_colors:
    ; Gleaming Hotline Horizontal Chrome Color-Cycle across the 8 Giant Rows + Tech Rails!
    lda wash_phase
    lsr
    and #$07
    tax
    lda hotline_row_pal + 0,x
    sta tmp0
    lda hotline_row_pal + 1,x
    sta tmp1
    lda hotline_row_pal + 2,x
    sta tmp2
    lda hotline_row_pal + 3,x
    sta tmp3
    lda hotline_row_pal + 4,x
    sta tmp4
    lda hotline_row_pal + 5,x
    sta tmp5
    lda hotline_row_pal + 6,x
    sta tmp6
    lda hotline_row_pal + 7,x
    sta tmp7

    ldy #$27
p4_fill_cram:
    lda tmp0
    sta COL10,y
    lda tmp1
    sta COL11,y
    lda tmp2
    sta COL12,y
    lda tmp3
    sta COL13,y
    lda tmp4
    sta COL14,y
    lda tmp5
    sta COL15,y
    lda tmp6
    sta COL16,y
    lda tmp7
    sta COL17,y
    dey
    bpl p4_fill_cram

    jmp update_rail_sprites

hotline_row_pal:
    ; Multicolor bit 3 ($08) + 3-bit bright metallic C64 colors (7=Yellow, 3=Cyan, 5=Green, 2=Red, 4=Purple, 6=Blue, 1=White)!
    !byte $0B, $0F, $09, $0F, $0D, $0B, $0C, $0E
    !byte $0B, $0F, $09, $0F, $0D, $0B, $0C, $0E

; ============================================================================
; PART 6 (idx 5): 3D Starfield Warp Zoom with Growing Colored Stars!
; - 24 Software 3D Stars ($61..$68: 1x1 -> 2x2 -> 4x4 -> 6x6 -> 8x8 supernova)
; - 8 Hardware Multicolor 3D Stars ($40..$43 + $D017/$D01D 48x42 Close-Up Zoom!)
; ============================================================================
fx_part5:
    inc star_sway

    ; 1. Erase previous frame's 24 software 3D stars in O(24)
    ldx #$17
p5_erase:
    lda star_erase_hi,x
    beq p5_er_next
    sta ptr0_hi
    lda star_erase_lo,x
    sta ptr0_lo
    ldy #$00
    lda #$60                ; clean space
    sta (ptr0_lo),y
    lda #$00
    sta star_erase_hi,x
p5_er_next:
    dex
    bpl p5_erase

    ; Gentle 3D camera sway around center (cx = 20 + [-2..+2], cy = 5 + [-1..+1])
    ldx star_sway
    lda ssin256,x
    cmp #$80
    ror
    cmp #$80
    ror
    cmp #$80
    ror
    cmp #$80
    ror
    cmp #$80
    ror                   ; -4..+3
    clc
    adc #$14                ; center col ~20
    sta tmp6                ; cx

    lda scos256,x
    cmp #$80
    ror
    cmp #$80
    ror
    cmp #$80
    ror
    cmp #$80
    ror
    cmp #$80
    ror
    cmp #$80
    ror                   ; -2..+1
    clc
    adc #$05                ; center row ~5
    sta tmp7                ; cy

    ; 2. Update & Project 24 Software 3D Stars (idx 0..23)
    ldx #$00
p5_sw_loop:
    stx tmp5
    lda star_z,x
    sec
    sbc #$01
    cmp #$03
    bcs p5_z_ok
    lda #$3E                ; respawn at z=62!
p5_z_ok:
    sta star_z,x
    tay
    lda star_inv_z64,y
    sta tmp1                ; unsigned perspective scale 1/z

    ; Screen col = cx + ((signed star_x * scale) >> 5)
    lda star3d_init_x,x
    sta tmp0
    jsr smul8_u8            ; A:tmp2 = signed_x * scale; shift left 3 -> >> 5!
    asl tmp2
    rol
    asl tmp2
    rol
    asl tmp2
    rol
    clc
    adc tmp6
    cmp #$28                ; 0..39?
    bcs p5_respawn_sw
    sta u_lo                ; projected col 0..39

    ; Screen row = cy + ((signed star_y * scale) >> 6)
    ldx tmp5
    lda star3d_init_y,x
    sta tmp0
    jsr smul8_u8            ; shift left 2 -> >> 6!
    asl tmp2
    rol
    asl tmp2
    rol
    clc
    adc tmp7
    cmp #$0B                ; 0..10?
    bcs p5_respawn_sw
    tay                     ; projected row 0..10

    ; Screen & ColorRAM address
    lda vp_scr_lo,y
    clc
    adc u_lo
    sta ptr0_lo
    sta ptr1_lo
    lda vp_scr_hi,y
    adc #$00
    sta ptr0_hi
    lda vp_col_hi,y
    adc #$00
    sta ptr1_hi

    ; Save erase address
    ldx tmp5
    lda ptr0_lo
    sta star_erase_lo,x
    lda ptr0_hi
    sta star_erase_hi,x

    ; Select Star Size Glyph ($61..$68) & Brightness from Depth Z!
    lda star_z,x
    lsr
    lsr
    lsr                   ; z >> 3 in 0..7 (0=closest, 7=farthest!)
    eor #$07                ; 0=farthest -> 7=closest!
    clc
    adc #$61                ; $61 (1x1 dot) .. $68 (8x8 blazing supernova!)
    ldy #$00
    sta (ptr0_lo),y

    ; Distant stars (z >= 48) start dim ($0B/$06), then bloom into vivid star3d_col[x]!
    lda star_z,x
    cmp #$32
    bcc p5_vivid_col
    lda #$0B
    jmp p5_set_scol
p5_vivid_col:
    lda star3d_col,x
p5_set_scol:
    sta (ptr1_lo),y
    jmp p5_sw_next

p5_respawn_sw:
    ldx tmp5
    lda #$3E
    sta star_z,x

p5_sw_next:
    ldx tmp5
    inx
    cpx #$18
    beq p5_hw_stars
    jmp p5_sw_loop

    ; 3. Update 8 Hardware Multicolor 3D Stars (idx 24..31 -> Sprites 0..7)
    ; Grow from $40 (3px) -> $41 (7px) -> $42 (13px) -> $43 (21px) -> $43 + X/Y EXPAND (48x42 px!)
p5_hw_stars:
    lda #$00
    sta $d010
    sta sprite_xexp
    sta sprite_yexp

    ldx #$00
p5_hw_loop:
    stx tmp5                ; sprite 0..7
    txa
    clc
    adc #$18
    tay                     ; star index 24..31
    lda star_z,y
    sec
    sbc #$01
    cmp #$04
    bcs p5_hw_zok
    lda #$3C
p5_hw_zok:
    sta star_z,y
    sta u_hi                ; current z (4..60)
    tax
    lda star_inv_z64,x
    sta tmp1                ; scale

    ; Pixel X = 184 + (signed_x * scale) >> 3  (full 24..340 wide star zoom!)
    lda tmp5
    clc
    adc #$18
    tax
    lda star3d_init_x,x
    sta tmp0
    jsr smul8_u8            ; A:tmp2 = signed_x * scale
    sta u_lo
    lda #$00
    ldy u_lo
    bpl p5_hx_pos
    lda #$FF
p5_hx_pos:
    sta v_hi                ; v_hi:u_lo:tmp2
    ldy #$05
p5_shx5:
    asl tmp2
    rol u_lo
    rol v_hi
    dey
    bne p5_shx5             ; v_hi:u_lo = (x * scale) >> 3!

    lda u_lo
    clc
    adc #$B8                ; + 184 center X
    sta u_lo
    lda v_hi
    adc #$00
    sta v_hi
    bpl p5_hx_nneg
    jmp p5_hw_respawn
p5_hx_nneg:
    cmp #$01
    bcc p5_hx_in
    beq p5_hx_chkhi
    jmp p5_hw_respawn
p5_hx_chkhi:
    lda u_lo
    cmp #$54                ; > 340?
    bcc p5_hx_in
    jmp p5_hw_respawn
p5_hx_in:
    lda v_hi
    bne p5_hx_ok
    lda u_lo
    cmp #$18                ; < 24?
    bcs p5_hx_ok
    jmp p5_hw_respawn
p5_hx_ok:

    ; Pixel Y = 160 + (signed_y * scale) >> 4
    lda tmp5
    clc
    adc #$18
    tax
    lda star3d_init_y,x
    sta tmp0
    jsr smul8_u8
    asl tmp2
    rol
    asl tmp2
    rol
    asl tmp2
    rol
    asl tmp2
    rol                     ; signed >> 4 (-45..+45)
    clc
    adc #$A0                ; + 160 center Y
    cmp #$7B                ; < 123?
    bcc p5_hw_respawn
    cmp #$CC                ; >= 204?
    bcs p5_hw_respawn
    sta v_lo                ; sprite Y

    ; Choose sprite frame ($40..$43) + hardware X/Y expansion when close to viewer!
    ldx tmp5
    lda u_hi                ; z
    cmp #$2E
    bcs p5_sf0
    cmp #$22
    bcs p5_sf1
    cmp #$17
    bcs p5_sf2
    cmp #$10
    bcs p5_sf3

    ; CLOSE-UP GIANT EXPANDED 48x42 STAR (z < 11)!
    lda sprite_xexp
    ora bit_mask8,x
    sta sprite_xexp
    lda sprite_yexp
    ora bit_mask8,x
    sta sprite_yexp
    ; Shift (-12, -10) so expanded 48x42 sprite stays centered on trajectory!
    lda u_lo
    sec
    sbc #$0C
    sta u_lo
    lda v_hi
    sbc #$00
    sta v_hi
    lda v_lo
    sec
    sbc #$08
    sta v_lo
    lda #$43
    jmp p5_set_sptr

p5_sf0: lda #$40
    jmp p5_set_sptr
p5_sf1: lda #$41
    jmp p5_set_sptr
p5_sf2: lda #$42
    jmp p5_set_sptr
p5_sf3: lda #$43

p5_set_sptr:
    sta SPRITE_PTRS,x
    lda star3d_col + 24,x
    sta $d027,x

    txa
    asl
    tay
    lda u_lo
    sta $d000,y
    lda v_lo
    sta $d001,y
    lda v_hi
    beq p5_hw_next
    lda $d010
    ora bit_mask8,x
    sta $d010
    jmp p5_hw_next

p5_hw_respawn:
    lda tmp5
    clc
    adc #$18
    tay
    lda #$3C
    sta star_z,y
    ; Hide off-screen for 1 frame while respawning
    ldx tmp5
    txa
    asl
    tay
    lda #$00
    sta $d001,y

p5_hw_next:
    ldx tmp5
    inx
    cpx #$08
    beq p5_hw_done
    jmp p5_hw_loop
p5_hw_done:
    rts

bit_mask8:
    !byte $01, $02, $04, $08, $10, $20, $40, $80

; ============================================================================
; Shared Sprite Choreographies for Parts 1–5
; ============================================================================
update_lissajous_orbs:
    inc spr_phase
    lda frame_lo
    lsr
    lsr
    and #$03
    ora #$44
    sta tmp0
    lda #$00
    sta $d010

    ldx #$00
ulo_loop:
    lda tmp0
    sta SPRITE_PTRS,x
    lda p0_orb_cols,x
    sta $d027,x

    txa
    asl
    asl
    asl
    asl
    asl                   ; * 32
    clc
    adc spr_phase
    tay
    lda sin256,y            ; 0..255
    clc
    adc #$2C                ; X in 44..299!
    sta tmp1
    lda #$00
    adc #$00
    sta tmp2

    tya
    asl
    clc
    adc spr_phase
    tay
    lda sin256,y
    lsr
    lsr                   ; 0..63
    clc
    adc #$80                ; Y in 128..191
    sta tmp3

    txa
    asl
    tay
    lda tmp1
    sta $d000,y
    lda tmp3
    sta $d001,y
    lda tmp2
    beq ulo_nx
    lda $d010
    ora bit_mask8,x
    sta $d010
ulo_nx:
    inx
    cpx #$08
    bcc ulo_loop
    rts

p0_orb_cols:
    !byte $07, $03, $0A, $0D, $0E, $04, $08, $05

update_side_diamonds:
    inc spr_phase
    lda frame_lo
    lsr
    lsr
    and #$03
    ora #$4C
    sta tmp0
    lda #$F0                ; Sprites 4..7 on right side (X = 320 -> $0140)
    sta $d010

    ldx #$00
usd_loop:
    lda tmp0
    sta SPRITE_PTRS,x
    txa
    clc
    adc p3_pat_tick
    and #$0F
    tay
    lda chk_pat_pal16,y
    sta $d027,x

    txa
    asl
    asl
    asl
    asl
    asl
    clc
    adc spr_phase
    tay
    lda sin256,y
    lsr
    lsr
    clc
    adc #$7E                ; Y in 126..189
    sta tmp1

    txa
    asl
    tay
    lda tmp1
    sta $d001,y
    cpx #$04
    bcc usd_left
    lda #$40                ; X = $0140 = 320
    jmp usd_stx
usd_left:
    lda #$1C                ; X = 28
usd_stx:
    sta $d000,y
    inx
    cpx #$08
    bcc usd_loop
    rts

update_ballblazer_sprites:
    inc spr_phase
    lda #$00
    sta $d010

    ; Sprites 0 & 1: Two dueling Ballblazer Rotofoil Craft ($48/$49)!
    lda frame_lo
    lsr
    lsr
    and #$01
    ora #$48
    sta SPRITE_PTRS + 0
    eor #$01
    sta SPRITE_PTRS + 1
    lda #$07                ; Gold Player 1 Rotofoil
    sta $d027
    lda #$03                ; Cyan Player 2 Rotofoil
    sta $d028

    ldy spr_phase
    lda sin256,y
    lsr                   ; 0..127
    clc
    adc #$44                ; X0 in 68..195
    sta $d000
    lda #$B6                ; Y0 = 182 (near foreground)
    sta $d001

    lda cos256,y
    lsr
    clc
    adc #$78                ; X1 in 120..247
    sta $d002
    lda #$9E                ; Y1 = 158 (mid-field)
    sta $d003

    ; Sprite 2: Bouncing Glowing Plasmorb ($4A) racing between the two Rotofoils!
    lda #$4A
    sta SPRITE_PTRS + 2
    lda #$0D                ; Bright Light-Green Plasmorb
    sta $d029
    tya
    asl
    tay
    lda sin256,y
    lsr
    clc
    adc #$68
    sta $d004
    tya
    asl
    tay
    lda sin256,y
    lsr
    lsr
    lsr                   ; 0..31 bounce!
    sta tmp0
    lda #$AC
    sec
    sbc tmp0
    sta $d005

    ; Disable Sprite 3, use Sprites 4 & 5 as Horizon Goalposts ($4B) panning with bb_angle!
    lda #$00
    sta $d007
    sta $d00D
    sta $d00F
    lda #$4B
    sta SPRITE_PTRS + 4
    sta SPRITE_PTRS + 5
    lda #$0A
    sta $d02B
    sta $d02C

    lda bb_angle
    asl
    asl
    tay
    lda sin256,y
    lsr                   ; 0..127 horizon pan!
    clc
    adc #$48
    sta $d008
    clc
    adc #$30                ; 48px wide goal opening!
    sta $d00A
    bcc ubb_nomsb
    lda #$20
    sta $d010
ubb_nomsb:
    lda #$7E                ; Sitting right on the Y=146 horizon laser!
    sta $d009
    sta $d00B
    rts

update_rail_sprites:
    inc spr_phase
    lda frame_lo
    lsr
    lsr
    and #$03
    ora #$4C
    sta tmp0
    lda #$00
    sta $d010

    ldx #$00
urs_loop:
    lda tmp0
    sta SPRITE_PTRS,x
    lda p0_orb_cols,x
    sta $d027,x

    txa
    asl
    asl
    asl
    asl
    asl
    clc
    adc spr_phase
    tay
    lda sin256,y
    clc
    adc #$28
    sta tmp1
    lda #$00
    adc #$00
    sta tmp2

    txa
    asl
    tay
    lda tmp1
    sta $d000,y
    cpx #$04
    bcc urs_top
    lda #$A6                ; Lower inner band Y=166 (behind giant 64px letters!)
    jmp urs_sty
urs_top:
    lda #$8A                ; Upper inner band Y=138 (behind giant 64px letters!)
urs_sty:
    sta $d001,y
    lda tmp2
    beq urs_nx
    lda $d010
    ora bit_mask8,x
    sta $d010
urs_nx:
    inx
    cpx #$08
    bcc urs_loop
    rts

; --- Runtime Buffers ---
p2_scan_buf:
    !fill 84, 0
star_z:
    !fill 32, 0
star_erase_lo:
    !fill 24, 0
star_erase_hi:
    !fill 24, 0
