; 7-Stage PAL Raster IRQ Chain + Double-IRQ Stabilizer

; --- IRQ 1: Line $28 (40) - Top Copper Frame & Logo Multicolor Mode ---
irq1:
    sta zp_a
    stx zp_x
    sty zp_y

    lda #$2B
irq1_wait:
    cmp $d012
    bne irq1_wait

    ; 6-line top copper border frame
    ldx #$00
irq1_bar:
    lda top_bar_pal,x
    sta $d020
    sta $d021
    ldy #$07
irq1_pad:
    dey
    bne irq1_pad
    bit $ea
    nop
    inx
    cpx #$07
    bne irq1_bar

    ; Logo Multicolor Bitmap Mode ($4400 screen, $6000 bitmap)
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
    !byte $09, $08, $07, $01, $07, $08, $00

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

    ; Wait until active pixels of line 106 finish before switching out of Bitmap Mode!
    ldx #$05
irq2_align:
    dex
    bne irq2_align
    bit $ea

    ; Switch to Hires Text Mode right in right border / hblank of line 106 (18 cyc)
    lda #$1B
    sta $d011
    lda #$C8
    sta $d016
    lda #$02
    sta $d018

    lda #$6B
    cmp $d012
    bne irq2_sync
irq2_sync:
    ; Exact cycle 3 on badline 107!
    !for i in range(32) {
        lda copper_buf + i
        sta $d020
        sta $d021
        !if (i % 8 == 0) {
            bit $ea
            nop
            nop
            nop
            nop
        } else {
            ldy #$09
            dey
            bne * - 1
            bit $ea
            nop
        }
    }

    ; Line 139 (Row 11 starts): black background + enable sprites
    lda #$00
    sta $d020
    sta $d021
    lda sprite_enable
    sta $d015

    lda #<irq3
    sta $fffe
    lda #>irq3
    sta $ffff
    lda #$B0
    sta $d012
    lda #$01
    sta $d019

    ldy zp_y
    ldx zp_x
    lda zp_a
    rti

; --- IRQ 3: Line $B0 (176) - Divider & Big 1x2 Main Scroller (Font #2) ---
irq3:
    sta zp_a
    stx zp_x
    sty zp_y

    lda #$B1
irq3_wait:
    cmp $d012
    bne irq3_wait

    lda #$0B
    sta $d021
    ldx #$07
irq3_div:
    dex
    bne irq3_div
    lda #$00
    sta $d021

    lda #$04
    sta $d018
    lda scroll_x_reg
    sta $d016

    lda #<irq4
    sta $fffe
    lda #>irq4
    sta $ffff
    lda #$C3
    sta $d012
    lda #$01
    sta $d019

    ldy zp_y
    ldx zp_x
    lda zp_a
    rti

; --- IRQ 4: Line $C3 (195) - Shimmering Horizon Bar above Water Reflection ---
irq4:
    sta zp_a
    stx zp_x
    sty zp_y

    ldx #$00
irq4_bar:
    lda horizon_pal_tab,x
    sta $d021
    ldy #$08
irq4_pad:
    dey
    bne irq4_pad
    nop
    inx
    cpx #$08
    bne irq4_bar

    lda #<irq5
    sta $fffe
    lda #>irq5
    sta $ffff
    lda #$DB
    sta $d012
    lda #$01
    sta $d019

    ldy zp_y
    ldx zp_x
    lda zp_a
    rti

; --- IRQ 5: Line $DB (219) - Restore Font #1 & 40-Column Mode ---
irq5:
    sta zp_a
    stx zp_x
    sty zp_y

    lda #$02
    sta $d018
    lda #$C8
    sta $d016

    lda #<irq6
    sta $fffe
    lda #>irq6
    sta $ffff
    lda #$EA
    sta $d012
    lda #$01
    sta $d019

    ldy zp_y
    ldx zp_x
    lda zp_a
    rti

; --- IRQ 6: Line $EA (234) - Reverse 1x1 Mini-Scroller ---
irq6:
    sta zp_a
    stx zp_x
    sty zp_y

    lda rev_x_reg
    sta $d016

    lda #<irq7
    sta $fffe
    lda #>irq7
    sta $ffff
    lda #$F4
    sta $d012
    lda #$01
    sta $d019

    ldy zp_y
    ldx zp_x
    lda zp_a
    rti

; --- IRQ 7: Line $F4 (244) - Bottom Copper Frame & CIA-Polled SID Music ---
irq7:
    sta zp_a
    stx zp_x
    sty zp_y

    lda #$C8
    sta $d016

    lda #$F6
irq7_wait:
    cmp $d012
    bne irq7_wait

    ldx #$00
irq7_bar:
    lda bot_bar_pal,x
    sta $d020
    sta $d021
    ldy #$07
irq7_pad:
    dey
    bne irq7_pad
    nop
    inx
    cpx #$07
    bne irq7_bar

    ; Poll CIA 1 Timer A ($DC04/$DC05 = $6C00 -> 35.64 Hz exact tempo)
    lda $dc0d
    and #$01
    beq irq7_no_sid
    jsr SID_PLAY
irq7_no_sid:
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
    !byte $08, $07, $01, $07, $08, $09, $00
