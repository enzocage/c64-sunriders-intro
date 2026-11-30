; ============================================================================
; Real-Time 6510 3D Engines:
;   1) Z-Sorted Perspective 3D Vector-Ball Engine (Cube & DNA Double-Helix)
;   2) Real-Time 3D Perspective Wireframe Crystal (2x2 Subpixel Rasterizer)
;   3) Real-Time 3D Perspective Radial Vortex Tunnel + 3D "SUNRIDER" Sprites
; ============================================================================

; --- 1) Z-Sorted Perspective 3D Vector-Balls ---
; Input: A = high byte of 1536-byte 3D table ($E0 = Cube, $32 = DNA Helix)
update_zsorted_3d:
    sta tmp3                ; base page

    lda frame_lo
    and #$01
    bne uz3_same
    inc anim3d_frame
    lda anim3d_frame
    and #$3F
    sta anim3d_frame
uz3_same:
    ; 9-bit offset = anim3d_frame * 8
    lda anim3d_frame
    lsr
    lsr
    lsr
    lsr
    lsr
    and #$01
    sta tmp2                ; page +0 or +1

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
    sta ptr_hi              ; x_lo page
    clc
    adc #$02
    sta ptr2_hi             ; y page
    clc
    adc #$02
    sta ptr3_hi             ; (msb<<7)|ptr page

    lda #$00
    sta tmp0                ; $D010 MSB accumulator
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
    lda #$F0                ; Nearest 4 spheres in front, farthest 4 behind text!
    sta $d01b
    rts

bit_mask3d:
    !byte $01, $02, $04, $08, $10, $20, $40, $80

; --- 2) Real-Time 3D Perspective Wireframe Crystal (Part 1) ---
render_wireframe_3d:
    ; Clear only dirty cells from previous frame
    ldx dirty_cnt
    beq wf_cleared
    dex
wf_clr_loop:
    lda dirty_lo,x
    sta ptr_lo
    lda dirty_hi,x
    sta ptr_hi
    ldy #$00
    lda #$20
    sta (ptr_lo),y
    dex
    bpl wf_clr_loop
    lda #$00
    sta dirty_cnt
wf_cleared:
    ; Advance 3D rotation
    lda frame_lo
    and #$01
    bne wf_calc_ptr
    inc wire_frame
    lda wire_frame
    and #$3F
    sta wire_frame

wf_calc_ptr:
    ; Compute offset = wire_frame * 6
    lda wire_frame
    asl
    sta tmp0                ; fr * 2 (0..126)
    asl
    sta tmp1                ; fr * 4 (0..252)
    lda #$00
    rol
    sta tmp2                ; hi bit of fr * 4

    lda tmp0
    clc
    adc tmp1
    sta tmp0                ; lo(fr * 6)
    lda tmp2
    adc #$00
    sta tmp1                ; hi(fr * 6)

    ; ptr = wire3d_x_tab + fr*6, ptr2 = wire3d_y_tab + fr*6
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
wf_load_verts:
    lda (ptr_lo),y
    sta vx_cur,y
    lda (ptr2_lo),y
    sta vy_cur,y
    dey
    bpl wf_load_verts

    ; Rasterize all 12 perspective 3D edges
    ldx #$00
    stx tmp3
wf_edge_loop:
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

    ; Binary midpoint subdivision (9 crisp points per edge)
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

    ; Plot main 5 points (0, 2, 4, 6, 8)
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

    ; Plot 4 quarter-segments with 3 interior points each (17 solid points per edge!)
    lda lx0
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
    beq wf_edges_done
    jmp wf_edge_loop

; Plots midpoint M and eighth-points (A+M)/2, (M+B)/2 between (A,X) and (seg_bx, seg_by)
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

seg_ax: !byte 0
seg_ay: !byte 0
seg_bx: !byte 0
seg_by: !byte 0
seg_mx: !byte 0
seg_my: !byte 0

wf_edges_done:
    ; Update 8 flanking spinning 3D Gyro-Stars ($68..$6F)
    ldx #$00
wf_gyro_loop:
    txa
    asl
    tay
    lda gyro_x_lo,x
    sta $d000,y

    txa
    asl
    asl
    asl
    clc
    adc spr_phase
    stx tmp0
    tax
    lda sin_copper_1,x
    ldx tmp0
    clc
    adc gyro_y_base,x
    sta $d001,y

    txa
    clc
    adc spr_anim
    and #$07
    ora #$68
    sta SPR_PTRS,x

    lda sprite_colors_tab,x
    sta $d027,x

    inx
    cpx #$08
    bne wf_gyro_loop

    lda #$F0                ; Sprites 4..7 on right side have X >= 256 (MSB=1)
    sta $d010
    lda #$00
    sta $d01b
    inc spr_phase
    lda frame_lo
    and #$03
    bne wf_done
    inc spr_anim
wf_done:
    rts

; Plot subpixel X (0..71), Y (0..17) into 2x2 Quadrant Canvas (Rows 9..17, Cols 2..37)
plot_subpixel:
    tya
    lsr
    tay                     ; char_row 0..8
    lda #$00
    rol
    asl
    sta tmp0                ; (py & 1) << 1

    txa
    lsr
    sta tmp1                ; char_col 0..35
    lda #$00
    rol
    ora tmp0                ; quadrant 0..3
    tax
    lda quad_bits,x
    sta tmp2                ; mask 1, 2, 4, or 8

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

    ; Record newly dirtied cell (if < 124)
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

quad_bits:
    !byte $01, $02, $04, $08

gyro_x_lo:
    !byte 34, 34, 34, 34, 48, 48, 48, 48   ; 48 + 256 = 304 on right side!
gyro_y_base:
    !byte 116, 134, 152, 170, 116, 134, 152, 170

vx_cur:
    !fill 6, 0
vy_cur:
    !fill 6, 0

; --- 3) Real-Time 3D Perspective Radial Vortex Tunnel + "SUNRIDER" Sprites (Part 2) ---
render_vortex_tunnel_3d:
    lda tunnel_half
    eor #$01
    sta tunnel_half
    bne rvt_bottom_half

    ; Advance tunnel camera once every 2 frames (when starting top half)
    dec tunnel_z
    lda frame_lo
    and #$02
    beq rvt_top_loop_init
    inc tunnel_twist

rvt_top_loop_init:
    ldx #$00
rvt_top_loop:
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
    cpx #$B4
    bne rvt_top_loop
    jmp rvt_sprites

rvt_bottom_half:
    ldx #$00
rvt_bot_loop:
    lda tunnel_v_tab + 180,x
    clc
    adc tunnel_z
    sta tmp0
    lda tunnel_u_tab + 180,x
    clc
    adc tunnel_twist
    eor tmp0
    and #$1F
    ora #$80
    sta ROW9 + 180,x
    inx
    cpx #$B4
    bne rvt_bot_loop

rvt_sprites:
    ; Animate 8 "S-U-N-R-I-D-E-R" 3D Letter Sprites ($70..$77) in a 3D Sine Wave!
    lda #$00
    sta tmp0                ; $D010 MSB
    ldx #$00
rvt_spr_loop:
    txa
    ora #$70
    sta SPR_PTRS,x

    ; Subtle horizontal + vertical 3D wave
    txa
    asl
    asl
    asl
    asl
    clc
    adc spr_phase
    tay
    lda sin_copper_2,y      ; 0..22
    clc
    adc letter_x_base,x
    sta tmp1
    lda letter_x_msb,x
    adc #$00
    beq rvt_no_m
    lda tmp0
    ora bit_mask3d,x
    sta tmp0
rvt_no_m:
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
    lda sin_spr_y,y         ; 136..188
    pha
    txa
    asl
    tay
    pla
    sta $d001,y

    lda letter_cols,x
    sta $d027,x

    inx
    cpx #$08
    bne rvt_spr_loop

    lda tmp0
    sta $d010
    lda #$00                ; Letters shine brightly in front of the 3D tunnel!
    sta $d01b
    inc spr_phase
    inc spr_phase
    rts

letter_x_base:
    !byte 58, 88, 118, 148, 178, 208, 238, 12   ; 7th letter: 256+12 = 268!
letter_x_msb:
    !byte 0, 0, 0, 0, 0, 0, 0, 1
letter_cols:
    !byte $07, $0A, $07, $03, $0D, $07, $0A, $07
