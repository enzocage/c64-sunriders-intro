; ============================================================================
; Constants & Zero-Page Map for Sunriders Demo #4: "COOL TIMES OVERDRIVE"
; Safe from Cool_Times_II.sid ($01, $A5..$AC, $02C0..$02D4, $07E9..$07F0, $CC00..$CEFF)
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
!let current_logo  = $0C
!let logo_swapped  = $0D

!let sc2x2_x       = $0E
!let sc2x2_reg     = $0F
!let sc2x2_half    = $10
!let sc2x2_ptr_lo  = $11
!let sc2x2_ptr_hi  = $12
!let scroll_paused = $13

!let rev_x         = $14
!let rev_x_reg     = $15
!let rev_ptr_lo    = $16
!let rev_ptr_hi    = $17

!let theme_idx     = $18
!let wash_phase    = $19
!let spr_phase     = $1A
!let spr_anim      = $1B
!let sprite_enable = $1C
!let sprite_xexp   = $1D
!let sprite_yexp   = $1E
!let key_lock      = $1F

; Part 1 (4x4 Big Extra Scroller) ZP
!let p1_x          = $20
!let p1_scroll_reg = $21
!let p1_col_step   = $22
!let p1_ptr_lo     = $23
!let p1_ptr_hi     = $24

; Part 5 (Hotline 8x8 Gigantic 64px Scroller) ZP
!let p5_x          = $25
!let p5_scroll_reg = $26
!let p5_col_step   = $27
!let p5_ptr_lo     = $28
!let p5_ptr_hi     = $29

; Part 2 / Part 3 / Part 4 / Part 6 Effect State ZP
!let p2_phase      = $2A
!let p2_cycle      = $2B
!let p3_angle      = $2C
!let p3_zoom       = $2D
!let p3_pat_tick   = $2E
!let bb_angle      = $2F
!let bb_cam_x_lo   = $30
!let bb_cam_x_hi   = $31
!let bb_cam_z_lo   = $32
!let bb_cam_z_hi   = $33
!let bb_row_idx    = $34
!let star_sway     = $35
!let p3_pass       = $36
!let sid_acc       = $37

; General 6510 Math & Pointer Scratch ($38..$59)
!let ptr0_lo       = $38
!let ptr0_hi       = $39
!let ptr1_lo       = $3A
!let ptr1_hi       = $3B
!let ptr2_lo       = $3C
!let ptr2_hi       = $3D
!let ptr3_lo       = $3E
!let ptr3_hi       = $3F

!let u_lo          = $40
!let u_hi          = $41
!let v_lo          = $42
!let v_hi          = $43
!let du_lo         = $44
!let du_hi         = $45
!let dv_lo         = $46
!let dv_hi         = $47
!let u2_lo         = $48
!let u2_hi         = $49
!let v2_lo         = $4A
!let v2_hi         = $4B
!let du2_lo        = $4C
!let du2_hi        = $4D
!let dv2_lo        = $4E
!let dv2_hi        = $4F

!let tmp0          = $50
!let tmp1          = $51
!let tmp2          = $52
!let tmp3          = $53
!let tmp4          = $54
!let tmp5          = $55
!let tmp6          = $56
!let tmp7          = $57

; Memory Layout Constants (VIC Bank 1: $4000..$7FFF)
!let HOTLINE_TAB   = $3800      ; 3072 B ($3800..$43FF): 48 chars x 8 cols x 8 rows
!let SCREEN_RAM    = $4400
!let SPRITE_PTRS   = $47F8
!let FONT_1X1      = $4800      ; $D018 = $12
!let SPRITES_MEM   = $5000      ; Pointers $40..$4F
!let BIG4X5_TAB    = $5400      ; 960 B ($5400..$57BF): 48 chars x 5 cols x 4 rows
!let FONT_2X2      = $5800      ; $D018 = $16 (2x2 multicolor dead-test-pet-uc)
!let LOGO_BITMAP   = $6000      ; $D018 = $18 (Rows 0..6 multicolor bitmap)
!let LOGOS_PACK    = $6900      ; ~10.5 KB compressed bank of all 8 logos ($6900..$9220)
!let LOGO_UNPACK   = $9300      ; 2800 B runtime depack scratch ($9300..$9DEF)
!let COLOR_RAM     = $D800

!let SID_LOAD      = $A000
!let SID_INIT      = $C000
!let SID_PLAY      = $C020

; Screen Row Addresses ($4400 + row * 40)
!let ROW7          = $4518
!let ROW8          = $4540
!let ROW9          = $4568
!let ROW10         = $4590
!let ROW11         = $45B8
!let ROW12         = $45E0
!let ROW13         = $4608
!let ROW14         = $4630
!let ROW15         = $4658
!let ROW16         = $4680
!let ROW17         = $46A8
!let ROW18         = $46D0
!let ROW19         = $46F8
!let ROW20         = $4720
!let ROW21         = $4748
!let ROW22         = $4770
!let ROW23         = $4798
!let ROW24         = $47C0

; Color RAM Row Addresses ($D800 + row * 40)
!let COL7          = $D918
!let COL8          = $D940
!let COL9          = $D968
!let COL10         = $D990
!let COL11         = $D9B8
!let COL12         = $D9E0
!let COL13         = $DA08
!let COL14         = $DA30
!let COL15         = $DA58
!let COL16         = $DA80
!let COL17         = $DAA8
!let COL18         = $DAD0
!let COL19         = $DAF8
!let COL20         = $DB20
!let COL21         = $DB48
!let COL22         = $DB70
!let COL23         = $DB98
!let COL24         = $DBC0
