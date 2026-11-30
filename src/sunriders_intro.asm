; ============================================================================
; THE SUNRIDERS - "SOLAR OVERDRIVE" 4-Part 3D Commodore 64 Demo (6510 ASM)
; Music: "Deadhead" by Felix Schmidt (1987)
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

    lda #$7F
    sta $dc0d
    sta $dd0d
    lda $dc0d
    lda $dd0d

    ; All RAM at $A000-$BFFF & $E000-$FFFF, I/O at $D000-$DFFF
    lda #$35
    sta $01

    ; Clear ZP ($02..$4F)
    lda #$00
    ldx #$02
clr_zp:
    sta $00,x
    inx
    cpx #$50
    bne clr_zp

    ; Step A: Relocate Deadhead.sid ($7400..$9FFF -> $A000..$CBFF, 44 pages)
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

    ; Step B: Relocate 3D Cube table ($6900..$6EFF -> $E000..$E5FF, 6 pages)
    lda #>CUBE3D_SRC
    ldx #>CUBE3D_BASE
    ldy #$06
    jsr copy_pages

    ; Step C: Relocate Font #3 2x2 Multicolor ($3800..$3FFF -> $7000..$77FF, 8 pages)
    lda #>FONT3_SRC
    ldx #>FONT3
    ldy #$08
    jsr copy_pages

    ; Clear rest of VIC Bank 1 ($6900..$6FFF & $7800..$7FFF)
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

    ; Initialize Scroller & FX State
    lda #$07
    sta scroll_x
    sta sc2x2_x
    lda #$C7
    sta scroll_x_reg
    lda #$D7
    sta sc2x2_reg
    lda #$02
    sta scroll_speed

    lda #<main_scrolltext
    sta scroll_ptr_lo
    lda #>main_scrolltext
    sta scroll_ptr_hi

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
    lda #$2A
    sta copper_t2
    lda #$60
    sta copper_t3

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
    lda #$09                ; Copper/Brown bevel shadow
    sta $d025
    lda #$01                ; White specular highlight
    sta $d026

    ; Setup initial Part 0
    jsr setup_part
    lda #$00
    sta flash_timer
    jsr render_copper_bars
    jsr update_color_wash
    lda #>CUBE3D_BASE
    jsr update_zsorted_3d

    ; Initialize Deadhead.sid (Felix Schmidt, 1987)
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
    bne ml_not_p0

    ; --- PART 0: 3D Vector Cube + 1x2 Water Reflection ---
    jsr render_copper_bars
    jsr update_main_scroll
    lda #>CUBE3D_BASE
    jsr update_zsorted_3d
    jmp ml_common

ml_not_p0:
    cmp #$01
    bne ml_not_p1

    ; --- PART 1: 3D Perspective Wireframe Crystal + 2x2 Scroller ---
    jsr render_wireframe_3d
    jsr update_scroll_2x2
    jmp ml_common

ml_not_p1:
    cmp #$02
    bne ml_part3

    ; --- PART 2: 3D Perspective Vortex Tunnel + SUNRIDER Sprites ---
    jsr render_vortex_tunnel_3d
    jsr update_scroll_2x2
    jmp ml_common

ml_part3:
    ; --- PART 3: 3D DNA Double-Helix + Scene Greetings + 2x2 Scroller ---
    jsr render_copper_bars
    lda #>HELIX3D_BASE
    jsr update_zsorted_3d
    jsr update_greets_pages
    jsr update_scroll_2x2

ml_common:
    jsr update_sid_vu
    jsr update_rev_scroll
    jsr update_color_wash
    jsr update_starfield
    jsr check_input
    jmp main_loop

; Helper: copy Y pages from src_hi=A to dst_hi=X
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

; Helper: zero Y pages starting at dst_hi=A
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
!include "engine3d.asm"
!include "effects.asm"
!include "../build/tables.asm"
!include "../build/scrolltexts.asm"

* = $2600
!include "../build/geo3d.asm"
logo_screen_src:
    !binary "../build/logo_screen.bin"
logo_color_src:
    !binary "../build/logo_color.bin"
copper_buf:
    !fill 32, 0
dirty_lo:
    !fill 128, 0
dirty_hi:
    !fill 128, 0

* = $3200
    !binary "../build/helix3d.bin"

* = $3800
    !binary "../build/font_2x2_shackled.bin"

* = $4800
    !binary "../build/font_1x1.bin"

* = $5000
    !binary "../build/font_1x2_mirror.bin"

* = $5800
    !binary "../build/sprites.bin"

* = $6000
    !binary "../build/logo_bitmap.bin"

* = $6900
    !binary "../build/cube3d.bin"

* = $7400
    !binary "../build/sid_deadhead.bin"
