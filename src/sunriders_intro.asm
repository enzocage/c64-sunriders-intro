; ============================================================================
; THE SUNRIDERS - Commodore 64 Intro (6510 Assembler)
; Music: "Cool Times II" by Felix Schmidt (1987)
; ============================================================================

!include "constants.asm"

* = $0801
basic_stub:
    !word basic_end
    !word 10
    !byte $9E, $32, $30, $36, $34, $00
basic_end:
    !word 0

* = $0810
start:
    sei
    cld
    ldx #$FF
    txs

    ; Disable CIA 1 & CIA 2 interrupts
    lda #$7F
    sta $dc0d
    sta $dd0d
    lda $dc0d
    lda $dd0d

    ; Map RAM at $A000-$BFFF and $E000-$FFFF, keep I/O at $D000-$DFFF
    lda #$35
    sta $01

    ; Clear intro ZP variables ($02..$2A)
    lda #$00
    ldx #$02
clr_zp:
    sta $00,x
    inx
    cpx #$2B
    bne clr_zp

    ; Relocate Cool_Times_II.sid ($7000..$9BFF -> $A000..$CBFF, 44 pages)
    lda #<SID_SRC
    sta ptr_lo
    lda #>SID_SRC
    sta ptr_hi
    lda #<SID_DST
    sta tmp0
    lda #>SID_DST
    sta tmp1
    ldx #$2C
copy_sid_page:
    ldy #$00
copy_sid_byte:
    lda (ptr_lo),y
    sta (tmp0),y
    iny
    bne copy_sid_byte
    inc ptr_hi
    inc tmp1
    dex
    bne copy_sid_page

    ; Clear SID runtime BSS workspace ($CC00..$CEFF)
    lda #$00
    tay
clr_sid_bss:
    sta $cc00,y
    sta $cd00,y
    sta $ce00,y
    iny
    bne clr_sid_bss

    ; Clear Text Screen ($4000..$43E7) to space ($20) & Color RAM ($D800..$DBE7) to $00
    ldx #$00
clr_scr:
    lda #$20
    sta TEXT_SCR,x
    sta TEXT_SCR + $100,x
    sta TEXT_SCR + $200,x
    sta TEXT_SCR + $2E8,x
    lda #$00
    sta COLOR_RAM,x
    sta COLOR_RAM + $100,x
    sta COLOR_RAM + $200,x
    sta COLOR_RAM + $2E8,x
    inx
    bne clr_scr

    ; Copy Sunriders Logo Screen RAM (280 B -> $4400) & Color RAM (280 B -> $D800)
    ldx #$00
copy_logo_p1:
    lda logo_screen_src,x
    sta LOGO_SCR,x
    lda logo_color_src,x
    sta COLOR_RAM,x
    inx
    bne copy_logo_p1

    ldx #$00
copy_logo_p2:
    lda logo_screen_src + $100,x
    sta LOGO_SCR + $100,x
    lda logo_color_src + $100,x
    sta COLOR_RAM + $100,x
    inx
    cpx #$18
    bne copy_logo_p2

    ; Initialize static text rows (11, 12, 13)
    ldx #$27
init_rows:
    lda info_line_1_txt,x
    sta ROW11,x
    lda info_line_2_txt,x
    sta ROW12,x
    lda vu_template_txt,x
    sta ROW13,x
    lda #$0F
    sta COL13,x
    dex
    bpl init_rows

    ; Initialize scroller & effect state
    lda #$07
    sta scroll_x
    lda #$C7
    sta scroll_x_reg
    lda #$02
    sta scroll_speed
    lda #<main_scrolltext
    sta scroll_ptr_lo
    lda #>main_scrolltext
    sta scroll_ptr_hi

    lda #$00
    sta rev_x
    lda #$C0
    sta rev_x_reg
    lda #<rev_scrolltext
    sta rev_ptr_lo
    lda #>rev_scrolltext
    sta rev_ptr_hi

    lda #$FF
    sta sprite_enable
    lda #$2A
    sta copper_t2
    lda #$60
    sta copper_t3

    ; Select VIC-II Bank 1 ($4000..$7FFF)
    lda $dd00
    and #$FC
    ora #$02
    sta $dd00

    ; Configure 8 Multicolor Sprites (0..3 in front of text, 4..7 behind text!)
    lda #$FF
    sta $d01c
    lda #$00
    sta $d017
    sta $d01d
    lda #$F0
    sta $d01b
    lda #$08
    sta $d025
    lda #$01
    sta $d026
    ldx #$07
init_spr_cols:
    lda sprite_colors_tab,x
    sta $d027,x
    dex
    bpl init_spr_cols

    ; Pre-populate first frame buffers
    jsr render_copper_bars
    jsr update_color_wash
    jsr update_sprites

    ; Initialize Cool_Times_II.sid + CIA 1 Timer A (35.64 Hz, no CIA IRQ)
    lda #$00
    sta $dc04
    lda #$6C
    sta $dc05
    lda #$00
    jsr SID_INIT
    jsr SID_PLAY
    lda #$11
    sta $dc0e
    lda $dc0d

    ; Install Raster IRQ 1 at line $28 (40)
    lda #$00
    sta $d020
    sta $d021
    lda #<irq1
    sta $fffe
    lda #>irq1
    sta $ffff
    lda #$1B
    sta $d011
    lda #$28
    sta $d012
    lda #$01
    sta $d019
    sta $d01a

    cli

main_loop:
    lda frame_flag
    beq main_loop
    lda #$00
    sta frame_flag

    jsr render_copper_bars
    jsr update_main_scroll
    jsr update_rev_scroll
    jsr update_color_wash
    jsr update_sid_vu
    jsr update_sprites
    jsr update_starfield
    jsr check_input
    jmp main_loop

!include "irq.asm"
!include "effects.asm"
!include "../build/tables.asm"
!include "../build/scrolltexts.asm"

* = $3000
logo_screen_src:
    !binary "../build/logo_screen.bin"
logo_color_src:
    !binary "../build/logo_color.bin"
copper_buf:
    !fill 32, 0

* = $4800
    !binary "../build/font_1x1.bin"

* = $5000
    !binary "../build/font_1x2_mirror.bin"

* = $5800
    !binary "../build/sprites.bin"

* = $6000
    !binary "../build/logo_bitmap.bin"

* = $7000
    !binary "../build/sid_cool_times.bin"
