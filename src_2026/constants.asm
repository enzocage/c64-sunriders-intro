; ============================================================================
; Constants & Zero-Page Map for "THE SUNRIDERS: ANNO 2026" (6-Part C64 Demo)
; Safe from Suggest.sid ($01, $A5..$AC, $02C0..$02D4, $07E9..$07F0)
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

!let sc2x2_x       = $0C
!let sc2x2_reg     = $0D
!let sc2x2_half    = $0E
!let sc2x2_ptr_lo  = $0F
!let sc2x2_ptr_hi  = $10
!let scroll_paused = $11

!let rev_x         = $12
!let rev_x_reg     = $13
!let rev_ptr_lo    = $14
!let rev_ptr_hi    = $15

!let theme_idx     = $16
!let wash_phase    = $17
!let spr_phase     = $18
!let spr_anim      = $19
!let sprite_enable = $1A
!let star_tick     = $1B
!let key_lock      = $1C

!let vu_prev1      = $1D
!let vu_prev2      = $1E
!let vu_prev3      = $1F
!let vu_val1       = $20
!let vu_val2       = $21
!let vu_val3       = $22
!let vu_decay      = $23

; 2026 FX State ZP
!let anim3d_frame  = $24
!let wire_frame    = $25
!let dirty_cnt     = $26
!let pl_t1         = $27
!let pl_t2         = $28
!let pl_t3         = $29
!let pl_half       = $2A
!let roto_frame    = $2B
!let roto_half     = $2C
!let floor_z       = $2D
!let floor_sway    = $2E
!let twister_rot   = $2F
!let twister_ph    = $30
!let tunnel_z      = $31
!let tunnel_twist  = $32
!let tunnel_half   = $33
!let greets_idx    = $34
!let greets_col    = $35
!let greets_tick   = $36

; Rotozoomer / General 16-bit ZP
!let ru_lo         = $37
!let ru_hi         = $38
!let rv_lo         = $39
!let rv_hi         = $3A
!let dux_lo        = $3B
!let dux_hi        = $3C
!let dvx_lo        = $3D
!let dvx_hi        = $3E
!let duy_lo        = $3F
!let duy_hi        = $40
!let dvy_lo        = $41
!let dvy_hi        = $42

!let tmp0          = $43
!let tmp1          = $44
!let tmp2          = $45
!let tmp3          = $46
!let ptr_lo        = $47
!let ptr_hi        = $48
!let ptr2_lo       = $49
!let ptr2_hi       = $4A
!let ptr3_lo       = $4B
!let ptr3_hi       = $4C

; Wireframe subdivision ZP
!let lx0           = $4D
!let ly0           = $4E
!let lx8           = $4F
!let ly8           = $50
!let lx4           = $51
!let ly4           = $52
!let lx2           = $53
!let ly2           = $54
!let lx6           = $55
!let ly6           = $56
!let line_col      = $57

; Memory Map
!let HELIX3D_BASE  = $3200
!let FONT3_SRC     = $3800

!let TEXT_SCR      = $4000
!let SPR_PTRS      = $43F8
!let LOGO_SCR      = $4400
!let FONT1         = $4800
!let TWISTER_SRC   = $5000
!let SPRITES       = $5800
!let LOGO_BMP      = $6000
!let CUBE3D_SRC    = $6900
!let FONT3         = $7000
!let SID_SRC       = $7400

!let SID_DST       = $A000
!let SID_INIT      = $C000
!let SID_PLAY      = $C020
!let CUBE3D_BASE   = $E000
!let TWISTER_CHR   = $E800
!let TWISTER_COL   = $EC00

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
!let ROW19         = TEXT_SCR + 19 * 40
!let ROW20         = TEXT_SCR + 20 * 40
!let ROW22         = TEXT_SCR + 22 * 40
!let ROW23         = TEXT_SCR + 23 * 40

!let COL8          = COLOR_RAM + 8 * 40
!let COL9          = COLOR_RAM + 9 * 40
!let COL10         = COLOR_RAM + 10 * 40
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
