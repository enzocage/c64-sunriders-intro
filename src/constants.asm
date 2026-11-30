; Zero-Page variables ($02..$3F) - safe from Cool_Times_II.sid ($01, $A5..$AC)
!let zp_a          = $02
!let zp_x          = $03
!let zp_y          = $04
!let frame_flag    = $05
!let frame_lo      = $06
!let frame_hi      = $07

!let scroll_x      = $08
!let scroll_x_reg  = $09
!let scroll_speed  = $0A
!let scroll_paused = $0B
!let scroll_ptr_lo = $0C
!let scroll_ptr_hi = $0D

!let rev_x         = $0E
!let rev_x_reg     = $0F
!let rev_ptr_lo    = $10
!let rev_ptr_hi    = $11

!let copper_t1     = $12
!let copper_t2     = $13
!let copper_t3     = $14
!let theme_idx     = $15
!let theme_timer   = $16
!let wash_phase    = $17
!let water_phase   = $18
!let spr_phase     = $19
!let spr_anim      = $1A
!let sprite_enable = $1B

!let vu_prev1      = $1C
!let vu_prev2      = $1D
!let vu_prev3      = $1E
!let vu_val1       = $1F
!let vu_val2       = $20
!let vu_val3       = $21
!let vu_decay      = $22

!let key_lock      = $23
!let star_tick     = $24
!let tmp0          = $25
!let tmp1          = $26
!let tmp2          = $27
!let tmp3          = $28
!let ptr_lo        = $29
!let ptr_hi        = $2A

; Memory Map Constants
!let TEXT_SCR  = $4000
!let SPR_PTRS  = $43F8
!let LOGO_SCR  = $4400
!let FONT1     = $4800
!let FONT2     = $5000
!let SPRITES   = $5800
!let LOGO_BMP  = $6000
!let SID_SRC   = $7000
!let SID_DST   = $A000
!let SID_INIT  = $C000
!let SID_PLAY  = $C020

!let SID_V1_HI = $CDF5
!let SID_V2_HI = $CDFC
!let SID_V3_HI = $CE03

!let COLOR_RAM = $D800
!let ROW11     = TEXT_SCR + 11 * 40
!let ROW12     = TEXT_SCR + 12 * 40
!let ROW13     = TEXT_SCR + 13 * 40
!let ROW14     = TEXT_SCR + 14 * 40
!let ROW16     = TEXT_SCR + 16 * 40
!let ROW17     = TEXT_SCR + 17 * 40
!let ROW19     = TEXT_SCR + 19 * 40
!let ROW20     = TEXT_SCR + 20 * 40
!let ROW22     = TEXT_SCR + 22 * 40
!let ROW23     = TEXT_SCR + 23 * 40

!let COL11     = COLOR_RAM + 11 * 40
!let COL12     = COLOR_RAM + 12 * 40
!let COL13     = COLOR_RAM + 13 * 40
!let COL14     = COLOR_RAM + 14 * 40
!let COL16     = COLOR_RAM + 16 * 40
!let COL17     = COLOR_RAM + 17 * 40
!let COL19     = COLOR_RAM + 19 * 40
!let COL20     = COLOR_RAM + 20 * 40
!let COL22     = COLOR_RAM + 22 * 40
!let COL23     = COLOR_RAM + 23 * 40
