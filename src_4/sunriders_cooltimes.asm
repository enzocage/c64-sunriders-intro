; ============================================================================
; THE SUNRIDERS — DEMO #4: "COOL TIMES OVERDRIVE" (6-Part 6510 Assembler Demo)
; - All 8 Logos from logos/ (LZ/RLE compressed, auto-cycled + Key 'L')
; - All Fonts from fonts/ (dead-test-font-c64-lc & dead-test-font-pet-uc-green)
; - Music: Cool_Times_II.sid by Felix Schmidt ($A000..$CBD4, 50 Hz)
; ============================================================================

!include "constants.asm"

* = $0801
basic_stub:
    !word basic_end
    !word 2026
    !byte $9E, $32, $30, $36, $34, $00
basic_end:
    !word 0

* = $0810
start:
    sei
    cld
    ldx #$FF
    txs

    lda #$7F
    sta $dc0d
    sta $dd0d
    lda $dc0d
    lda $dd0d

    ; Enable RAM + I/O ($D000..$DFFF), bank out BASIC & KERNAL ROMs
    lda #$35
    sta $01

    ; Clear Zero-Page ($02..$58)
    lda #$00
    ldx #$02
clr_zp:
    sta $00,x
    inx
    cpx #$59
    bcc clr_zp

    ; Clear Cool_Times_II.sid BSS ($CC00..$CEFF)
    lda #$00
    tay
clr_sid_bss:
    sta $cc00,y
    sta $cd00,y
    sta $ce00,y
    iny
    bne clr_sid_bss

    ; Clear Screen RAM ($4400..$47E7) & Color RAM ($D800..$DBE7)
    ldx #$00
clr_scr:
    lda #$60
    sta SCREEN_RAM + $000,x
    sta SCREEN_RAM + $100,x
    sta SCREEN_RAM + $200,x
    sta SCREEN_RAM + $2E8,x
    lda #$01
    sta COLOR_RAM + $000,x
    sta COLOR_RAM + $100,x
    sta COLOR_RAM + $200,x
    sta COLOR_RAM + $2E8,x
    inx
    bne clr_scr

    ; Clear Permanent 2x2 Scroller Rows (21..22) to char $20 (space in dead_pet_uc!)
    ldx #$27
clr_perm_sc:
    lda #$20
    sta ROW21,x
    lda #$A0
    sta ROW22,x
    lda #$20
    sta ROW23,x
    dex
    bpl clr_perm_sc

    ; Select VIC-II Bank 1 ($4000..$7FFF) -> $DD00 bits 0..1 = %10
    lda $dd00
    and #$FC
    ora #$02
    sta $dd00

    ; Initialize all 4 independent scrolltext pointers
    lda #$07
    sta sc2x2_x
    sta p1_x
    sta p5_x
    lda #$D7
    sta sc2x2_reg
    sta p1_scroll_reg
    sta p5_scroll_reg
    lda #$C0
    sta rev_x_reg

    lda #<scroll2x2_text
    sta sc2x2_ptr_lo
    lda #>scroll2x2_text
    sta sc2x2_ptr_hi

    lda #<scroll_sub_lc_text
    sta rev_ptr_lo
    lda #>scroll_sub_lc_text
    sta rev_ptr_hi

    lda #<part1_extra_text
    sta p1_ptr_lo
    lda #>part1_extra_text
    sta p1_ptr_hi

    lda #<part5_hotline_text
    sta p5_ptr_lo
    lda #>part5_hotline_text
    sta p5_ptr_hi

    ; Initialize Theme & Part 1 (idx 0, installs Logo #1!)
    jsr apply_theme_palette
    lda #$00
    sta current_part
    jsr setup_part

    ; Initialize Cool_Times_II.sid (Subtune 0, native CIA1 timer $6C00 = 35.64 Hz!)
    lda #$FF
    sta sid_acc
    lda #$00
    tax
    tay
    jsr SID_INIT

    ; Start 5-Stage PAL Raster IRQ Chain at $28 (Line 40)
    lda #<irq1
    sta $fffe
    lda #>irq1
    sta $ffff
    lda #$28
    sta $d012
    lda #$1B
    sta $d011
    lda #$01
    sta $d019
    sta $d01a

    cli

main_loop:
    lda frame_flag
    beq main_loop
    lda #$00
    sta frame_flag

    jsr update_scroll_2x2
    jsr update_rev_scroll
    jsr run_active_part
    jsr check_input
    jmp main_loop

!include "irq.asm"
!include "fx4.asm"
!include "parts_ui.asm"
!include "../build_4/tables4.asm"
!include "../build_4/scrolltexts4.asm"

; ============================================================================
; Binary Data Segments (Non-Overlapping Layout $3400..$CBD4)
; ============================================================================
* = HOTLINE_TAB
    !binary "../build_4/hotline_8x8.bin"

* = FONT_1X1
    !binary "../build_4/font_1x1.bin"

* = SPRITES_MEM
    !binary "../build_4/sprites.bin"

* = BIG4X5_TAB
    !binary "../build_4/big_4x5.bin"

* = FONT_2X2
    !binary "../build_4/font_2x2_deadpet.bin"

* = LOGOS_PACK
    !binary "../build_4/logos_pack.bin"

* = SID_LOAD
    !binary "../build_4/sid_cooltimes.bin"
