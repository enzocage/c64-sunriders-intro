; ============================================================================
; Unified 6-Stage PAL Raster IRQ Chain for All 6 Demo Parts
; - Y=40..106:  Top Solar Frame + New "THE SUNRIDERS" Logo (logo2.jpg)
; - Y=107..112: Copper Divider -> Row 8 Header + Rows 9..17 Widescreen FX Viewport
; - Y=195..202: Horizon Copper Bar -> Rows 19..20 Giant 2x2 Multicolor Bevel Font
; - Y=219..243: Starfield + Reverse 1x1 Mini-Scroller
; - Y=244..252: Bottom Solar Frame + Suggest.sid 50 Hz Playback
; ============================================================================

; --- IRQ 1: Line $28 (40) - Top Frame & Logo2 Multicolor Bitmap ---
irq1:
    sta zp_a
    stx zp_x
    sty zp_y

    lda #$2B
irq1_wait:
    cmp $d012
    bne irq1_wait

    ldx #$00
irq1_bar:
    lda top_bar_pal,x
    ldy flash_timer
    beq irq1_nof
    lda #$01
irq1_nof:
    sta $d020
    sta $d021
    ldy #$07
irq1_pad:
    dey
    bne irq1_pad
    nop
    inx
    cpx #$07
    bne irq1_bar

    lda #$00
    sta $d020
    sta $d021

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
    !byte $09, $08, $0A, $07, $01, $08, $00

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

    ; Let line 106 finish rendering bottom scanline of Logo2 cleanly
    ldx #$05
irq2_align:
    dex
    bne irq2_align
    bit $ea

    ; Switch to Hires Text Mode (Font #1 at $4800) in hblank of line 106
    lda #$1B
    sta $d011
    lda #$C8
    sta $d016
    lda #$02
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
    bne irq2_hdr

    lda #$00
    sta $d020
    sta $d021
    lda sprite_enable
    sta $d015

    lda #<irq3
    sta $fffe
    lda #>irq3
    sta $ffff
    lda #$C3
    sta $d012
    lda #$01
    sta $d019

    ldy zp_y
    ldx zp_x
    lda zp_a
    rti

mid_bar_pal:
    !byte $09, $08, $07, $01, $08, $00

; --- IRQ 3: Line $C3 (195) - Horizon Bar & Giant 2x2 Multicolor Scroller ---
irq3:
    sta zp_a
    stx zp_x
    sty zp_y

    ldx #$00
irq3_bar:
    lda horizon_pal_tab,x
    sta $d021
    ldy #$08
irq3_pad:
    dey
    bne irq3_pad
    nop
    inx
    cpx #$08
    bne irq3_bar

    ; Giant 2x2 Multicolor Bevel Font (#3 at $7000) on Rows 19..20!
    lda #$0C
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
    lda #$DB
    sta $d012
    lda #$01
    sta $d019

    ldy zp_y
    ldx zp_x
    lda zp_a
    rti

; --- IRQ 4: Line $DB (219) - Restore Font #1 & Hires 40-Column Mode ---
irq4:
    sta zp_a
    stx zp_x
    sty zp_y

    lda #$02
    sta $d018
    lda #$C8
    sta $d016

    lda #<irq5
    sta $fffe
    lda #>irq5
    sta $ffff
    lda #$EA
    sta $d012
    lda #$01
    sta $d019

    ldy zp_y
    ldx zp_x
    lda zp_a
    rti

; --- IRQ 5: Line $EA (234) - Reverse 1x1 Mini-Scroller on Row 23 ---
irq5:
    sta zp_a
    stx zp_x
    sty zp_y

    lda rev_x_reg
    sta $d016

    lda #<irq6
    sta $fffe
    lda #>irq6
    sta $ffff
    lda #$F4
    sta $d012
    lda #$01
    sta $d019

    ldy zp_y
    ldx zp_x
    lda zp_a
    rti

; --- IRQ 6: Line $F4 (244) - Bottom Solar Frame & Suggest.sid 50Hz Playback ---
irq6:
    sta zp_a
    stx zp_x
    sty zp_y

    lda #$C8
    sta $d016

    lda #$F6
irq6_wait:
    cmp $d012
    bne irq6_wait

    ldx #$00
irq6_bar:
    lda bot_bar_pal,x
    ldy flash_timer
    beq irq6_nof
    lda #$07
irq6_nof:
    sta $d020
    sta $d021
    ldy #$07
irq6_pad:
    dey
    bne irq6_pad
    nop
    inx
    cpx #$07
    bne irq6_bar

    jsr SID_PLAY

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
    !byte $08, $0A, $07, $01, $07, $09, $00
