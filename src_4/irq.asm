; ============================================================================
; Multi-Part PAL Raster IRQ Chain for Sunriders Demo #4 ("COOL TIMES OVERDRIVE")
; - Y=40..106:  Top Solar Frame + Active Multicolor Logo (1 of all 8 logos!)
; - Y=107..122: Mid Copper Bar + Row 8 Dead-Test Header
; - Y=123..210: 11-Row Main Effect Viewport (Rows 9..19) with Per-Part Splits
; - Y=211..234: Horizon Copper Bar + Permanent 2x2 Multicolor Bevel Scroller
; - Y=235..242: Permanent Reverse Mixed-Case 1x1 Sub-Scroller
; - Y=243..251: Bottom Solar Frame + Cool_Times_II.sid 50 Hz Playback
; ============================================================================

; --- IRQ 1: Line $28 (40) - Top Solar Frame & Multicolor Logo Bitmap ---
irq1:
    sta zp_a
    stx zp_x
    sty zp_y

    lda #$2A
irq1_w0:
    cmp $d012
    bcs irq1_w0

    ldx #$00
irq1_bar:
    lda top_bar_pal,x
    ldy flash_timer
    beq irq1_nof
    lda #$01
irq1_nof:
    sta $d020
    sta $d021
    lda $d012
irq1_nextl:
    cmp $d012
    beq irq1_nextl
    inx
    cpx #$06
    bcc irq1_bar

    lda #$00
    sta $d020
    sta $d021

    ; Multicolor Bitmap Mode: Screen $4400 + Bitmap $6000 ($D018 = $18)
    lda #$3B
    sta $d011
    lda #$D8
    sta $d016
    lda #$18
    sta $d018
    lda #$00
    sta $d015

    lda #<irq2
    sta $fffe
    lda #>irq2
    sta $ffff
    lda #$69
    sta $d012
    lda #$01
    sta $d019

    ldy zp_y
    ldx zp_x
    lda zp_a
    rti

top_bar_pal:
    !byte $09, $08, $0A, $07, $01, $08

; --- IRQ 2: Line $69 (105) -> Double-IRQ Stabilizer at $6A (106) ---
irq2:
    sta zp_a
    stx zp_x
    sty zp_y

    lda #<irq2_stable
    sta $fffe
    lda #>irq2_stable
    sta $ffff
    inc $d012
    lda #$01
    sta $d019
    cli
    !for i in range(14) {
        nop
    }

irq2_stable:
    pla
    pla
    pla

    ldx #$05
irq2_align:
    dex
    bne irq2_align
    bit $ea

    ; Switch cleanly in hblank of Y=106 to Hires Text Mode (Screen $4400, Font #1 $4800 -> $12)
    lda #$1B
    sta $d011
    lda #$C8
    sta $d016
    lda #$12
    sta $d018

    ; 6-line Solar Copper Divider on Row 7 (Y=107..112)
    ldx #$00
irq2_hdr:
    lda mid_bar_pal,x
    sta $d020
    sta $d021
    ldy #$07
irq2_hpad:
    dey
    bne irq2_hpad
    inx
    cpx #$06
    bcc irq2_hdr

    lda #$00
    sta $d020
    sta $d021

    ; Enable Viewport Sprites & Hardware X/Y Expansion (used by Part 6 Close-Up Stars!)
    lda sprite_enable
    sta $d015
    lda sprite_xexp
    sta $d01d
    lda sprite_yexp
    sta $d017

    lda #<irq_vp
    sta $fffe
    lda #>irq_vp
    sta $ffff
    lda #$7A
    sta $d012
    lda #$01
    sta $d019

    ldy zp_y
    ldx zp_x
    lda zp_a
    rti

mid_bar_pal:
    !byte $09, $08, $07, $01, $08, $00

; --- IRQ VP: Line $7A (122) - Per-Part Viewport Splits (Rows 9..19) ---
irq_vp:
    sta zp_a
    stx zp_x
    sty zp_y

    lda current_part
    beq ivp_part0           ; Part 1: Big 4x4 Extra Scrollline (Rows 12..15)
    cmp #$01
    bne ivp_not1
    jmp ivp_part1           ; Part 2: 78-Scanline Moving Color-Cycle Copper Bars
ivp_not1:
    cmp #$02
    beq ivp_part2           ; Part 3: Deep Royal-Blue Checkerboard Contrast BG
    cmp #$03
    beq ivp_part3           ; Part 4: Ballblazer Horizon Laser + Royal-Blue Ground
    cmp #$04
    beq ivp_part4           ; Part 5: Gigantic 64px Hotline Scroller (Rows 10..17)

    ; Part 6: Direct schedule to Bottom Horizon Bar ($D2 = 210)
ivp_to_irq3:
    lda #<irq3
    sta $fffe
    lda #>irq3
    sta $ffff
    lda #$D2
    sta $d012
    lda #$01
    sta $d019
    ldy zp_y
    ldx zp_x
    lda zp_a
    rti

ivp_part2:
    lda #$06
    sta $d021
    jmp ivp_to_irq3

ivp_part0:
    lda #<irq_p1_on
    sta $fffe
    lda #>irq_p1_on
    sta $ffff
    lda #$92                ; Y=146 (just before Row 12 = 147)
    sta $d012
    lda #$01
    sta $d019
    ldy zp_y
    ldx zp_x
    lda zp_a
    rti

ivp_part3:
    lda #<irq_p4_horizon
    sta $fffe
    lda #>irq_p4_horizon
    sta $ffff
    lda #$90                ; Y=144 (horizon laser at bottom of Row 11!)
    sta $d012
    lda #$01
    sta $d019
    ldy zp_y
    ldx zp_x
    lda zp_a
    rti

ivp_part4:
    lda #<irq_p5_on
    sta $fffe
    lda #>irq_p5_on
    sta $ffff
    lda #$82                ; Y=130 (just before Row 10 = 131)
    sta $d012
    lda #$01
    sta $d019
    ldy zp_y
    ldx zp_x
    lda zp_a
    rti

; --- Part 2 Scanline-Synced Moving Color-Cycle Raster Bars (Y=127..204) ---
ivp_part1:
    ldx #$00
    ldy #$7F
ivp_p2_loop:
    lda p2_scan_buf,x
ivp_p2_wait:
    cpy $d012
    bcs ivp_p2_wait
    sta $d020
    sta $d021
    iny
    inx
    cpx #$4E                ; 78 scanlines (127..204), clean 4px margin below Row 8!
    bcc ivp_p2_loop

    lda #$00
    sta $d020
    sta $d021
    jmp ivp_to_irq3

; --- Part 1 Sub-IRQs: Smooth Multicolor 4x4 Extra Scrollline on Rows 12..15 ---
irq_p1_on:
    sta zp_a
    lda #$09
    sta $d022
    lda #$01
    sta $d023
    lda p1_scroll_reg
    sta $d016

    lda #<irq_p1_off
    sta $fffe
    lda #>irq_p1_off
    sta $ffff
    lda #$B2                ; Y=178 (end of Row 15)
    sta $d012
    lda #$01
    sta $d019
    lda zp_a
    rti

irq_p1_off:
    sta zp_a
    lda #$C8
    sta $d016

    lda #<irq3
    sta $fffe
    lda #>irq3
    sta $ffff
    lda #$D2
    sta $d012
    lda #$01
    sta $d019
    lda zp_a
    rti

; --- Part 4 Sub-IRQ: Ballblazer Horizon Laser & Royal-Blue 3D Checker Ground ---
irq_p4_horizon:
    sta zp_a
    stx zp_x

    lda #$91
ip4_w1:
    cmp $d012
    bcs ip4_w1
    lda #$03                ; Cyan horizon glow (Y=145)
    sta $d021

    lda #$92
ip4_w2:
    cmp $d012
    bcs ip4_w2
    lda #$01                ; White horizon laser (Y=146)
    sta $d021

    ldx #$08
ip4_pad:
    dex
    bne ip4_pad
    lda #$06                ; Classic Ballblazer deep royal-blue alternate checker tile!
    sta $d021

    lda #<irq3
    sta $fffe
    lda #>irq3
    sta $ffff
    lda #$D2
    sta $d012
    lda #$01
    sta $d019

    ldx zp_x
    lda zp_a
    rti

; --- Part 5 Sub-IRQs: Gigantic 64px Hotline Scroller on Rows 10..17 ---
irq_p5_on:
    sta zp_a
    lda #$06                ; Metallic steel-blue 3D bevel shadow
    sta $d022
    lda #$01                ; Blazing white specular edge
    sta $d023
    lda p5_scroll_reg
    sta $d016

    lda #<irq_p5_off
    sta $fffe
    lda #>irq_p5_off
    sta $ffff
    lda #$C2                ; Y=194 (end of Row 17)
    sta $d012
    lda #$01
    sta $d019
    lda zp_a
    rti

irq_p5_off:
    sta zp_a
    lda #$C8
    sta $d016

    lda #<irq3
    sta $fffe
    lda #>irq3
    sta $ffff
    lda #$D2
    sta $d012
    lda #$01
    sta $d019
    lda zp_a
    rti

; --- IRQ 3: Line $D2 (210) - Horizon Copper Bar & Permanent 2x2 Scroller ---
irq3:
    sta zp_a
    stx zp_x
    sty zp_y

    ; Mask off viewport sprites so expanded Part-6 stars stay strictly inside viewport!
    lda #$00
    sta $d015
    sta $d017
    sta $d01d
    sta $d020
    sta $d021

    ldx #$00
    ldy #$D3
irq3_bar:
    lda horizon_pal_tab,x
irq3_bw:
    cpy $d012
    bcs irq3_bw
    sta $d021
    iny
    inx
    cpx #$07
    bcc irq3_bar

    lda #$00
    sta $d021

    ; Permanent 2x2 Multicolor Bevel Dead-Test Font ($5800 -> $D018 = $16) on Rows 21..22!
    lda #$16
    sta $d018
    lda #$09
    sta $d022
    lda #$01
    sta $d023
    lda sc2x2_reg
    sta $d016

    lda #<irq4
    sta $fffe
    lda #>irq4
    sta $ffff
    lda #$EA                ; Y=234 (just before Row 23 = 235)
    sta $d012
    lda #$01
    sta $d019

    ldy zp_y
    ldx zp_x
    lda zp_a
    rti

; --- IRQ 4: Line $EA (234) - Permanent Parallax Mixed-Case 1x1 Sub-Scroller ---
irq4:
    sta zp_a
    stx zp_x

    ; Wait until hblank of Y=234 so Row 22 finishes rendering Font #2 cleanly!
    ldx #$06
irq4_hb:
    dex
    bne irq4_hb

    lda #$12                ; Font #1 ($4800: dead-test-font-c64-lc!)
    sta $d018
    lda rev_x_reg
    sta $d016

    lda #<irq5
    sta $fffe
    lda #>irq5
    sta $ffff
    lda #$F3                ; Y=243 (Row 24)
    sta $d012
    lda #$01
    sta $d019

    ldx zp_x
    lda zp_a
    rti

; --- IRQ 5: Line $F3 (243) - Bottom Solar Frame & Cool_Times_II.sid 50 Hz ---
irq5:
    sta zp_a
    stx zp_x
    sty zp_y

    lda #$C8
    sta $d016

    ldx #$00
    ldy #$F5
irq5_bar:
    lda bot_bar_pal,x
    pha
    lda flash_timer
    beq irq5_nof
    pla
    lda #$07
    jmp irq5_st
irq5_nof:
    pla
irq5_st:
    cpy $d012
    bcs irq5_st
    sta $d020
    sta $d021
    iny
    inx
    cpx #$06
    bcc irq5_bar

    lda #$00
    sta $d020
    sta $d021

    ; Cool_Times_II.sid uses CIA1 Timer A = $6C00 (27,648 cycles = 35.6354 Hz).
    ; 19,656 PAL cycles/frame / 27,648 = 182 / 256 ($B6) exact fractional step!
    lda sid_acc
    clc
    adc #$B6
    sta sid_acc
    bcc irq5_skip_sid
    jsr SID_PLAY
irq5_skip_sid:
    inc frame_flag

    lda #<irq1
    sta $fffe
    lda #>irq1
    sta $ffff
    lda #$28
    sta $d012
    lda #$01
    sta $d019

    ldy zp_y
    ldx zp_x
    lda zp_a
    rti

bot_bar_pal:
    !byte $08, $0A, $07, $01, $07, $09
