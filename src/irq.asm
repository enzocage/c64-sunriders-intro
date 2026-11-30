; ============================================================================
; Unified Multi-Part 7-Stage PAL Raster IRQ Chain + Double-IRQ Stabilizer
; ============================================================================

; --- IRQ 1: Line $28 (40) - Top Copper Frame & Sunriders Multicolor Logo ---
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

    ; Sunriders Logo Multicolor Bitmap Mode ($4400 screen, $6000 bitmap)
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

    ; Let line 106 finish rendering bottom scanline of Logo cleanly
    ldx #$03
irq2_align:
    dex
    bne irq2_align

    ; Switch to Hires Text Mode (Font #1 at $4800) in hblank of line 106
    lda #$1B
    sta $d011
    lda #$C8
    sta $d016
    lda #$02
    sta $d018

    ; Constant-time test: (current_part + 1) & 2 == 0 for Parts 0 & 3, != 0 for Parts 1 & 2!
    ldx current_part
    inx
    txa
    and #$02
    beq irq2_full_copper
    jmp irq2_short_header

irq2_full_copper:
    lda #$6B
    cmp $d012
    bne irq2_sync
irq2_sync:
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
    jmp irq2_finish

irq2_short_header:
    ldx #$00
irq2_sh_loop:
    lda short_hdr_pal,x
    sta $d020
    sta $d021
    ldy #$07
irq2_sh_pad:
    dey
    bne irq2_sh_pad
    inx
    cpx #$06
    bne irq2_sh_loop

irq2_finish:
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

short_hdr_pal:
    !byte $09, $08, $07, $01, $08, $00

; --- IRQ 3: Line $B0 (176) - Part 0 1x2 Scroller Switch (Font #2) ---
irq3:
    sta zp_a
    stx zp_x
    sty zp_y

    lda current_part
    bne irq3_keep_3d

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

irq3_keep_3d:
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

; --- IRQ 4: Line $C3 (195) - Horizon Bar & Scroller Mode for Rows 19..20 ---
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

    lda current_part
    beq irq4_water_mode

    ; Parts 1, 2, 3: Giant 2x2 Multicolor Bevel Font (#3 at $7000) on Rows 19..20!
    lda #$0C
    sta $d018
    lda #$09
    sta $d022
    lda #$01
    sta $d023
    lda sc2x2_reg
    sta $d016
    jmp irq4_next

irq4_water_mode:
    lda #$04
    sta $d018
    lda scroll_x_reg
    sta $d016

irq4_next:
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

; --- IRQ 5: Line $DB (219) - Restore Font #1 & Hires 40-Column Mode ---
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

; --- IRQ 6: Line $EA (234) - Reverse 1x1 Mini-Scroller on Row 23 ---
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

; --- IRQ 7: Line $F4 (244) - Bottom Copper Frame & Deadhead.sid 50Hz Playback ---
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
    ldy flash_timer
    beq irq7_nof
    lda #$07
irq7_nof:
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

    ; Play Deadhead.sid at rock-solid 50 Hz PAL frame rate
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
    !byte $08, $07, $01, $07, $08, $09, $00
