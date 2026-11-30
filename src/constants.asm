; ============================================================================
; Zero-Page & Memory Map Constants for "THE SUNRIDERS - SOLAR OVERDRIVE"
; Safe from Deadhead.sid ($01, $A5..$AC, $02C0..$02D4, $07E9..$07F0)
; ============================================================================

!let zp_a          = $02
!let zp_x          = $03
!let zp_y          = $04
!let frame_flag    = $05
!let frame_lo      = $06
!let frame_hi      = $07

!let current_part  = $08
!let part_timer_lo = $09
!let part_timer_hi = $0A
!let flash_timer   = $0B

!let scroll_x      = $0C
!let scroll_x_reg  = $0D
!let scroll_speed  = $0E
!let scroll_paused = $0F
!let scroll_ptr_lo = $10
!let scroll_ptr_hi = $11

!let sc2x2_x       = $12
!let sc2x2_reg     = $13
!let sc2x2_half    = $14
!let sc2x2_ptr_lo  = $15
!let sc2x2_ptr_hi  = $16

!let rev_x         = $17
!let rev_x_reg     = $18
!let rev_ptr_lo    = $19
!let rev_ptr_hi    = $1A

!let copper_t1     = $1B
!let copper_t2     = $1C
!let copper_t3     = $1D
!let theme_idx     = $1E
!let wash_phase    = $1F
!let water_phase   = $20
!let spr_phase     = $21
!let spr_anim      = $22
!let sprite_enable = $23

!let vu_prev1      = $24
!let vu_prev2      = $25
!let vu_prev3      = $26
!let vu_val1       = $27
!let vu_val2       = $28
!let vu_val3       = $29
!let vu_decay      = $2A

!let key_lock      = $2B
!let star_tick     = $2C

; 3D Engine ZP
!let anim3d_frame  = $2D
!let wire_frame    = $2E
!let dirty_cnt     = $2F
!let tunnel_z      = $30
!let tunnel_twist  = $31
!let tunnel_half   = $32
!let greets_idx    = $33
!let greets_col    = $34
!let greets_tick   = $35

!let tmp0          = $36
!let tmp1          = $37
!let tmp2          = $38
!let tmp3          = $39
!let ptr_lo        = $3A
!let ptr_hi        = $3B
!let ptr2_lo       = $3C
!let ptr2_hi       = $3D
!let ptr3_lo       = $3E
!let ptr3_hi       = $3F

; Line interpolation ZP for 3D wireframe
!let lx0           = $40
!let ly0           = $41
!let lx8           = $42
!let ly8           = $43
!let lx4           = $44
!let ly4           = $45
!let lx2           = $46
!let ly2           = $47
!let lx6           = $48
!let ly6           = $49
!let line_col      = $4A

; Memory Map
!let HELIX3D_BASE  = $3200
!let FONT3_SRC     = $3800

!let TEXT_SCR      = $4000
!let SPR_PTRS      = $43F8
!let LOGO_SCR      = $4400
!let FONT1         = $4800
!let FONT2         = $5000
!let SPRITES       = $5800
!let LOGO_BMP      = $6000
!let CUBE3D_SRC    = $6900
!let FONT3         = $7000
!let SID_SRC       = $7400

!let SID_DST       = $A000
!let SID_INIT      = $C000
!let SID_PLAY      = $C020
!let CUBE3D_BASE   = $E000

!let SID_V1_HI     = $CDF5
!let SID_V2_HI     = $CDFC
!let SID_V3_HI     = $CE03

!let COLOR_RAM     = $D800
!let ROW8          = TEXT_SCR + 8 * 40
!let ROW9          = TEXT_SCR + 9 * 40
!let ROW10         = TEXT_SCR + 10 * 40
!let ROW11         = TEXT_SCR + 11 * 40
!let ROW12         = TEXT_SCR + 12 * 40
!let ROW13         = TEXT_SCR + 13 * 40
!let ROW14         = TEXT_SCR + 14 * 40
!let ROW15         = TEXT_SCR + 15 * 40
!let ROW16         = TEXT_SCR + 16 * 40
!let ROW17         = TEXT_SCR + 17 * 40
!let ROW18         = TEXT_SCR + 18 * 40
!let ROW19         = TEXT_SCR + 19 * 40
!let ROW20         = TEXT_SCR + 20 * 40
!let ROW22         = TEXT_SCR + 22 * 40
!let ROW23         = TEXT_SCR + 23 * 40

!let COL8          = COLOR_RAM + 8 * 40
!let COL9          = COLOR_RAM + 9 * 40
!let COL11         = COLOR_RAM + 11 * 40
!let COL12         = COLOR_RAM + 12 * 40
!let COL13         = COLOR_RAM + 13 * 40
!let COL14         = COLOR_RAM + 14 * 40
!let COL15         = COLOR_RAM + 15 * 40
!let COL16         = COLOR_RAM + 16 * 40
!let COL17         = COLOR_RAM + 17 * 40
!let COL19         = COLOR_RAM + 19 * 40
!let COL20         = COLOR_RAM + 20 * 40
!let COL22         = COLOR_RAM + 22 * 40
!let COL23         = COLOR_RAM + 23 * 40
