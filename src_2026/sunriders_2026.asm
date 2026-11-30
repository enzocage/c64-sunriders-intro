; ============================================================================
; THE SUNRIDERS — "ANNO 2026" 6-Part C64 Megademo (6510 Assembler)
; Logo: logo2.jpg | Music: "Suggest" by Felix Schmidt (1987)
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

    lda #$35
    sta $01

    ; Clear ZP ($02..$5A)
    lda #$00
    ldx #$02
clr_zp:
    sta $00,x
    inx
    cpx #$5B
    bne clr_zp

    ; Step A: Relocate Suggest.sid ($7400..$9FFF -> $A000..$CBFF, 44 pages)
    lda #>SID_SRC
    ldx #>SID_DST
    ldy #$2C
    jsr copy_pages

    ; Clear SID BSS ($CC00..$CEFF)
    lda #$00
    tay
clr_sid_bss:
    sta $cc00,y
    sta $cd00,y
    sta $ce00,y
    iny
    bne clr_sid_bss

    ; Step B: Relocate 3D Cube ($6900..$6EFF -> $E000..$E5FF, 6 pages)
    lda #>CUBE3D_SRC
    ldx #>CUBE3D_BASE
    ldy #$06
    jsr copy_pages

    ; Step C: Relocate 3D Solid Twister ($5000..$57FF -> $E800..$EFFF, 8 pages)
    lda #>TWISTER_SRC
    ldx #>TWISTER_CHR
    ldy #$08
    jsr copy_pages

    ; Step D: Relocate Font #3 2x2 Multicolor ($3800..$3FFF -> $7000..$77FF, 8 pages)
    lda #>FONT3_SRC
    ldx #>FONT3
    ldy #$08
    jsr copy_pages

    ; Clear staging areas inside VIC Bank 1 ($5000..$57FF, $6900..$6FFF, $7800..$7FFF)
    lda #$50
    ldy #$08
    jsr zero_pages
    lda #$69
    ldy #$07
    jsr zero_pages
    lda #$78
    ldy #$08
    jsr zero_pages

    ; Clear Text Screen ($4000..$43E7) & Color RAM ($D800..$DBE7)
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

    ; Copy New Sunriders Logo2 Screen RAM (280 B -> $4400) & Color RAM (280 B -> $D800)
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

    ; Initialize Scrollers
    lda #$07
    sta sc2x2_x
    lda #$D7
    sta sc2x2_reg
    lda #<scroll2x2_text
    sta sc2x2_ptr_lo
    lda #>scroll2x2_text
    sta sc2x2_ptr_hi

    lda #$C0
    sta rev_x_reg
    lda #<rev_scrolltext
    sta rev_ptr_lo
    lda #>rev_scrolltext
    sta rev_ptr_hi

    lda #$FF
    sta sprite_enable

    ; Select VIC-II Bank 1 ($4000..$7FFF)
    lda $dd00
    and #$FC
    ora #$02
    sta $dd00

    ; Configure 8 Multicolor Sprites
    lda #$FF
    sta $d01c
    lda #$00
    sta $d017
    sta $d01d
    lda #$09
    sta $d025
    lda #$01
    sta $d026

    ; Setup Part 0
    jsr setup_part
    lda #$00
    sta flash_timer
    jsr update_color_wash

    ; Initialize Suggest.sid (Felix Schmidt, 1987)
    lda #$00
    jsr SID_INIT
    jsr SID_PLAY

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

    lda current_part
    bne ml_chk1
    jsr fx_part0_plasma
    jmp ml_common
ml_chk1:
    cmp #$01
    bne ml_chk2
    jsr fx_part1_rotozoom
    jmp ml_common
ml_chk2:
    cmp #$02
    bne ml_chk3
    jsr fx_part2_floor3d
    jmp ml_common
ml_chk3:
    cmp #$03
    bne ml_chk4
    jsr fx_part3_twister3d
    jmp ml_common
ml_chk4:
    cmp #$04
    bne ml_part5
    jsr fx_part4_the_lab
    jmp ml_common
ml_part5:
    jsr fx_part5_vortex_greets

ml_common:
    jsr update_sid_vu
    jsr update_scroll_2x2
    jsr update_rev_scroll
    jsr update_color_wash
    jsr update_starfield
    jsr check_input
    jmp main_loop

copy_pages:
    sta ptr_hi
    stx ptr2_hi
    sty tmp0
    lda #$00
    sta ptr_lo
    sta ptr2_lo
cp_page:
    ldy #$00
cp_byte:
    lda (ptr_lo),y
    sta (ptr2_lo),y
    iny
    bne cp_byte
    inc ptr_hi
    inc ptr2_hi
    dec tmp0
    bne cp_page
    rts

zero_pages:
    sta ptr_hi
    sty tmp0
    lda #$00
    sta ptr_lo
zp_page:
    ldy #$00
    lda #$00
zp_byte:
    sta (ptr_lo),y
    iny
    bne zp_byte
    inc ptr_hi
    dec tmp0
    bne zp_page
    rts

!include "irq.asm"
!include "fx2026.asm"
!include "parts_ui.asm"
!include "../build_2026/tables.asm"
!include "../build_2026/scrolltexts.asm"

* = $2300
!include "../build_2026/geo2026.asm"
logo_screen_src:
    !binary "../build_2026/logo_screen.bin"
logo_color_src:
    !binary "../build_2026/logo_color.bin"
plasma_x_buf:
    !fill 40, 0
dirty_lo:
    !fill 128, 0
dirty_hi:
    !fill 128, 0

* = $3200
    !binary "../build_2026/helix3d.bin"

* = $3800
    !binary "../build_2026/font_2x2_shackled.bin"

* = $4800
    !binary "../build_2026/font_1x1.bin"

* = $5000
    !binary "../build_2026/twister3d.bin"

* = $5800
    !binary "../build_2026/sprites.bin"

* = $6000
    !binary "../build_2026/logo_bitmap.bin"

* = $6900
    !binary "../build_2026/cube3d.bin"

* = $7400
    !binary "../build_2026/sid_suggest.bin"
