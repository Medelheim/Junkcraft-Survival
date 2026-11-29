; The others on the dump, and the sprites.
;
;   RAT        runs at you when you are close, bites
;   GULL       circles, swoops, steals a random piece of junk (not with a
;              SHIELD) and flies off with it
;   EXCAVATOR  32x32, slow, tough; drops its MOTOR when beaten
;   SHRIMP     radioactive, only moves in the slime; bites, makes you sick
;   ALIEN      a hairy, colourful flea: hops about, hugs you, you get dizzy
;   TRAMP      wanders and talks (A next to him); can't be hurt
; A_* numbers come from world.inc (in the order of ACTOR_IDS in world.py).

A_POOF = 7              ; the puff of smoke an actor leaves
A_THROWN = 8            ; junk flying (a_hp = the item, a_hit = who threw it)

.segment "BSS"
ab_x0: .res 1           ; an actor's body box
ab_y0: .res 1
ab_x1: .res 1
ab_y1: .res 1
cb_x0: .res 1           ; the box it is tested against
cb_y0: .res 1
cb_x1: .res 1
cb_y1: .res 1
act_i: .res 1
nx:    .res 1           ; where an actor tries to step
ny:    .res 1
first: .res 1
dm_act:  .res 1
dm_what: .res 1
dm_i:    .res 1
dm_end:  .res 1
qt:      .res 4         ; draw_q16: the 4 tiles
qj:      .res 1
qswap:   .res 1
th_p:    .res 1
d_live: .res 1
d_t:    .res 1
d_y:    .res 1

.segment "CODE"

.proc spawn_actors
    ldx #MAX_ACT - 1
    lda #0
:   sta a_type,x
    dex
    bpl :-
    ldx scr
    lda scr_act_lo,x
    sta ptr
    lda scr_act_hi,x
    sta ptr+1
    ldy #0
    lda (ptr),y
    sta tmp
    iny
    ldx #0
loop:
    cpx tmp
    bcs done
    lda (ptr),y
    iny
    sta a_type,x
    sty tmp+1
    tay
    lda en_hp,y
    sta a_hp,x
    ldy tmp+1
    lda (ptr),y
    iny
    sta a_x,x
    lda (ptr),y
    iny
    sta a_y,x
    jsr random
    and #31
    sta a_t,x
    lda #0
    sta a_st,x
    sta a_dx,x
    sta a_dy,x
    sta a_face,x
    sta a_flash,x
    sta a_anim,x
    sta a_acc,x
    sta a_hop,x
    lda #$FF
    sta a_hit,x
    inx
    bne loop
done:
    rts
.endproc

; ---------------------------------------------------------------- every frame

.proc actors_update
    ldx #0
loop:
    stx act_i
    lda a_type,x
    beq next
    jsr pick_target
    ldx act_i
    lda a_type,x
    tay
    lda ai_hi-1,y
    pha
    lda ai_lo-1,y
    pha
    rts                 ; to the actor's routine, which returns to after:
after:
    ldx act_i
    lda state
    cmp #ST_PLAY
    bne done
    jsr meet_player
    ldx act_i
    lda state
    cmp #ST_PLAY
    bne done
next:
    ldx act_i
    inx
    cpx #MAX_ACT
    beq :+
    jmp loop
:   lda two_p           ; and the other player
    beq done
    jsr swap_players
    ldx #0
:   stx act_i
    jsr meet_player
    lda state
    cmp #ST_PLAY
    bne :+
    ldx act_i
    inx
    cpx #MAX_ACT
    bne :-
:   jmp swap_players
done:
    rts
.endproc

; actor act_i and the player in px...: hit by the swing, touching
.proc meet_player
    ldx act_i
    lda a_type,x
    beq no
    cmp #A_POOF
    bcs no              ; smoke and flying junk
    ldy driving         ; in the car: it knocks them over
    beq :+
    lda cur_p
    cmp drv_p
    bne no
    jmp ram
:   jsr hit_by_swing
    ldx act_i
    lda a_type,x
    beq no
    cmp #A_POOF
    bcs no
    jmp touch_player
no:
    rts
.endproc

; the car (driven by the player in px...) runs into actor X
.proc ram
    lda a_type,x
    cmp #A_TRAMP
    beq out
    lda a_flash,x
    beq :+
out:
    rts
:
    jsr body_box
    lda px
    clc
    adc #CAR_L
    sta cb_x0
    adc #CAR_R - CAR_L
    sta cb_x1
    lda py
    clc
    adc #CAR_T
    sta cb_y0
    adc #CAR_B - CAR_T
    sta cb_y1
    jsr overlap
    bcc out
    lda #SFX_HIT
    jsr sfx
    lda #20
    sta a_flash,x
    lda #0
    sta a_t,x
    dec a_hp,x
    beq dead
    lda #0              ; away from the middle of the car
    sta a_dx,x
    sta a_dy,x
    lda px
    clc
    adc #8
    cmp a_x,x
    beq :++
    bcc :+
    dec a_dx,x
    bne :++
:   inc a_dx,x
:   lda py
    clc
    adc #8
    cmp a_y,x
    beq :++
    bcc :+
    dec a_dy,x
    bne :++
:   inc a_dy,x
:   lda #10
    sta tmp+3
:   lda a_x,x
    clc
    adc a_dx,x
    sta nx
    lda a_y,x
    clc
    adc a_dy,x
    sta ny
    jsr try_step
    bcs no
    dec tmp+3
    bne :-
no:
    rts
dead:
    lda a_type,x
    cmp #A_EXCAVATOR
    bne :+
    jsr drop_motor
:   lda #A_POOF
    sta a_type,x
    lda #16
    sta a_t,x
    lda #0
    sta a_hop,x
    lda #SFX_KILL
    jmp sfx
.endproc

; each AI routine ends with jmp ai_done
ai_done = actors_update::after

ai_lo: .lobytes ai_rat-1, ai_gull-1, ai_dig-1, ai_shrimp-1, ai_alien-1, ai_tramp-1, ai_poof-1, ai_thrown-1
ai_hi: .hibytes ai_rat-1, ai_gull-1, ai_dig-1, ai_shrimp-1, ai_alien-1, ai_tramp-1, ai_poof-1, ai_thrown-1

; an actor backing off after a bite (a_st = 1): keep going until a_t runs out
.proc back_off
    lda a_t,x           ; (a blocked step sets a_t to 0)
    beq :+
    dec a_t,x
    bne :++
:   lda #0
    sta a_st,x
:   jsr actor_move
    jmp ai_done
.endproc

.proc ai_rat
    lda a_st,x
    beq :+
    jmp back_off
:
    lda a_type,x
    tay
    lda en_sight,y
    jsr near_player
    bcc wander
    jsr toward_player
    jmp go
wander:
    lda a_t,x
    beq :+
    dec a_t,x
    jmp go
:   jsr random_dir
    jsr random
    and #31
    ora #32
    sta a_t,x
go:
    jsr actor_move
    jmp ai_done
.endproc

.proc ai_gull
    lda a_st,x
    cmp #2
    beq leave
    cmp #1
    beq swoop
    lda a_t,x           ; circling
    beq :+
    dec a_t,x
    jmp fly
:   lda #A_GULL
    tay
    lda en_sight,y
    jsr near_player
    bcc :+
    lda #1
    sta a_st,x
    jsr toward_player
    lda #50
    sta a_t,x
    jmp fly
:   jsr toward_player   ; gulls come for you, wobbling
    jsr random
    and #1
    beq :+
    jsr random_dir
:   lda a_dx,x
    ora a_dy,x
    bne :+
    lda #1
    sta a_dx,x
:   jsr random
    and #31
    ora #24
    sta a_t,x
    jmp fly
swoop:
    dec a_t,x
    bne fly
    lda #0
    sta a_st,x
    lda #30
    sta a_t,x
fly:
    jsr actor_move
    jmp ai_done
leave:
    jsr actor_move
    ldx act_i
    lda a_y,x
    cmp #MAP_TOP - 4
    bcs :+
    lda #0              ; gone with the junk
    sta a_type,x
:   jmp ai_done
.endproc

.proc ai_dig
    lda a_st,x
    beq :+
    jmp back_off
:   lda a_t,x
    beq :+
    dec a_t,x
    jmp go
:   lda #20
    sta a_t,x
    lda #A_EXCAVATOR
    tay
    lda en_sight,y
    jsr near_player
    bcc :+
    jsr toward_player
    jsr one_axis
    jmp go
:   jsr random_dir
    jsr one_axis
go:
    jsr actor_move
    jmp ai_done
.endproc

.proc ai_shrimp
    lda a_st,x
    beq :+
    jmp back_off
:   lda a_t,x
    beq :+
    dec a_t,x
    jmp go
:   lda #40
    sta a_t,x
    lda #A_SHRIMP
    tay
    lda en_sight,y
    jsr near_player
    bcc :+
    jsr toward_player
    jmp go
:   jsr random_dir
go:
    jsr actor_move
    jmp ai_done
.endproc

.proc ai_alien
    lda a_st,x
    bne hop
    lda #0
    sta a_hop,x
    dec a_t,x
    bne done
    lda #1              ; jump
    sta a_st,x
    lda #16
    sta a_t,x
    lda #A_ALIEN
    tay
    lda en_sight,y
    jsr near_player
    bcc :+
    jsr toward_player
    jmp hop
:   jsr random_dir
hop:
    ldy a_t,x
    lda hop_arc,y
    sta a_hop,x
    jsr actor_move
    ldx act_i
    dec a_t,x
    bne done
    lda #0
    sta a_st,x
    sta a_hop,x
    jsr random
    and #31
    ora #24
    sta a_t,x
done:
    jmp ai_done
.endproc
hop_arc: .byte 0, 2, 4, 6, 7, 8, 9, 9, 10, 9, 9, 8, 7, 6, 4, 2, 0

.proc ai_tramp
    lda a_t,x
    beq :+
    dec a_t,x
    jmp go
:   jsr random_dir
    jsr random
    and #63
    ora #64
    sta a_t,x
go:
    jsr actor_move
    jmp ai_done
.endproc

; flying junk: a_hp = the item, a_hit = who threw it, a_t = frames left.
; It flies over everything; it knocks the first other it hits, the other
; player can catch it, and where it stops it lands on free ground
.proc ai_thrown
    lda a_x,x
    clc
    adc a_dx,x
    cmp #241
    bcs to_land         ; the edges of the screen
    sta a_x,x
    lda a_y,x
    clc
    adc a_dy,x
    cmp #MAP_TOP - 4
    bcc to_land
    cmp #MAP_TOP + MAP_H * 16 - 15
    bcs to_land
    sta a_y,x
    ldy a_t,x
    lda thr_arc,y
    sta a_hop,x
    jmp :+
to_land:
    jmp land
:   lda #4              ; its box
    jsr thr_box
    ldx #0              ; does it hit someone?
hits:
    stx th_p
    cpx act_i
    beq hnext
    lda a_type,x
    beq hnext
    cmp #A_POOF
    bcs hnext
    cmp #A_TRAMP
    beq hnext
    jsr body_box
    jsr overlap
    bcs hit
hnext:
    ldx th_p
    inx
    cpx #MAX_ACT
    bne hits
    ldx act_i
    lda two_p           ; the other player catches it
    beq fly
    lda a_hit,x
    bne p1
    lda p2_save + (ko - px)
    bne fly
    lda p2_save
    ldy p2_save + (py - px)
    jsr dist
    cmp #12
    bcs fly
    ldy #1
    bne catch
p1:
    lda ko
    bne fly
    lda px
    ldy py
    jsr dist
    cmp #12
    bcs fly
    ldy #0
catch:
    lda a_hp,x
    jsr give_item
    ldx act_i
    bcc fly             ; hands full: it flies on
    lda #0
    sta a_type,x
    lda #SFX_PICKUP
    jsr sfx
    jsr sayi
    .byte "CAUGHT IT!", 0
    jmp ai_done
fly:
    ldx act_i
    dec a_t,x
    bne :+
    jmp land
:   jmp ai_done
hit:
    lda #SFX_HIT        ; X = the one it hit
    jsr sfx
    lda #12
    sta a_flash,x
    lda #0              ; it stops them for a moment
    sta a_t,x
    dec a_hp,x
    bne land
    lda a_type,x
    cmp #A_EXCAVATOR
    bne :+
    jsr drop_motor
:   lda #A_POOF
    sta a_type,x
    lda #16
    sta a_t,x
    lda #0
    sta a_hop,x
    lda #SFX_KILL
    jsr sfx
land:
    ldx act_i
    lda #0
    sta a_hop,x
    stx dm_act
    lda a_hp,x
    clc
    adc #T_ITEM
    ldy #4
    jsr drop_near
    ldx act_i
    bcs gone
    lda a_hp,x          ; nowhere to land: back to the thrower
    ldy a_hit,x
    jsr give_item
    ldx act_i
gone:
    lda #0
    sta a_type,x
    jmp ai_done
.endproc
thr_arc: .byte 0,1,3,4,5,6,7,8,9,9,10,10,10,10,10,9,9,8,7,6,5,4,3,1,0

; cb_* = the box of flying junk X, A pixels in from its 16x16 picture
.proc thr_box
    sta tmp
    lda a_x,x
    clc
    adc tmp
    sta cb_x0
    lda a_x,x
    clc
    adc #16
    sec
    sbc tmp
    sta cb_x1
    lda a_y,x
    clc
    adc tmp
    sta cb_y0
    lda a_y,x
    clc
    adc #16
    sec
    sbc tmp
    sta cb_y1
    rts
.endproc

.proc ai_poof
    dec a_t,x
    bne :+
    lda #0
    sta a_type,x
:   jmp ai_done
.endproc

; ---------------------------------------------------------------- helpers

; tgt_x, tgt_y = the player actor X goes for: the nearer one that is
; not out cold
.proc pick_target
    lda px
    sta tgt_x
    lda py
    sta tgt_y
    lda two_p
    beq done
    lda p2_save + (ko - px)
    bne done            ; the other is out cold: this one
    lda ko
    bne other           ; this one is out cold: the other
    lda px
    ldy py
    jsr dist
    sta d_live
    lda p2_save
    ldy p2_save + (py - px)
    jsr dist
    cmp d_live
    bcs done
other:
    lda p2_save
    sta tgt_x
    lda p2_save + (py - px)
    sta tgt_y
done:
    rts
.endproc

; A = how far actor X is from pixel A, Y (the longer of the two ways)
.proc dist
    sty d_y
    sec
    sbc a_x,x
    bcs :+
    eor #$FF
    adc #1
:   sta d_t
    lda d_y
    sec
    sbc a_y,x
    bcs :+
    eor #$FF
    adc #1
:   cmp d_t
    bcs :+
    lda d_t
:   rts
.endproc

; carry set if the target (tgt_x, tgt_y) is within A pixels of actor X
.proc near_player
    sta tmp
    lda a_x,x
    sec
    sbc tgt_x
    bcs :+
    eor #$FF
    adc #1
:   cmp tmp
    bcs no
    lda a_y,x
    sec
    sbc tgt_y
    bcs :+
    eor #$FF
    adc #1
:   cmp tmp
    bcs no
    sec
    rts
no:
    clc
    rts
.endproc

; a_dx, a_dy of actor X: towards the target (the excavator aims with its middle)
.proc toward_player
    lda tgt_x
    ldy a_type,x
    cpy #A_EXCAVATOR
    bne :+
    sec
    sbc #8
    bcs :+
    lda #0
:   sta tmp
    lda #0
    sta a_dx,x
    lda a_x,x
    cmp tmp
    beq :++
    bcc :+
    dec a_dx,x
    bne :++
:   inc a_dx,x
:   lda tgt_y
    ldy a_type,x
    cpy #A_EXCAVATOR
    bne :+
    sec
    sbc #16
:   sta tmp
    lda #0
    sta a_dy,x
    lda a_y,x
    cmp tmp
    beq :++
    bcc :+
    dec a_dy,x
    bne :++
:   inc a_dy,x
:   rts
.endproc

; keep only one of a_dx, a_dy (the excavator drives straight)
.proc one_axis
    lda a_dx,x
    beq done
    lda a_dy,x
    beq done
    jsr random
    and #1
    beq :+
    lda #0
    sta a_dx,x
    rts
:   lda #0
    sta a_dy,x
done:
    rts
.endproc

.proc random_dir
    jsr random
    and #7
    tay
    lda dir_dx,y
    sta a_dx,x
    lda dir_dy,y
    sta a_dy,x
    rts
.endproc
dir_dx: .byte 0, 1, 1, 1, 0, $FF, $FF, $FF
dir_dy: .byte $FF, $FF, 0, 1, 1, 1, 0, $FF

; move actor X by a_dx, a_dy at its speed. A blocked step makes it think
; again (a_t = 0).
.proc actor_move
    lda a_dx,x
    beq :+
    and #$40            ; facing: left = flipped
    sta a_face,x
:   lda a_dx,x
    ora a_dy,x
    bne :+
    rts
:   inc a_anim,x
    ldy a_type,x
    lda en_speed,y
    ldy a_st,x          ; swooping and fleeing gulls are quick
    beq :+
    cpy #A_GULL
    asl a
    bcc :+
    lda #255
:   clc
    adc a_acc,x
    sta a_acc,x
    lsr a
    lsr a
    lsr a
    lsr a
    sta tmp+3
    lda a_acc,x
    and #$0F
    sta a_acc,x
    lda tmp+3
    beq done
step:
    lda a_x,x           ; x first
    clc
    adc a_dx,x
    sta nx
    lda a_y,x
    sta ny
    lda a_dx,x
    beq :+
    jsr try_step
    bcs blocked
:   lda a_x,x
    sta nx
    lda a_y,x
    clc
    adc a_dy,x
    sta ny
    lda a_dy,x
    beq :+
    jsr try_step
    bcs blocked
:   dec tmp+3
    bne step
done:
    rts
blocked:
    lda a_type,x
    cmp #A_GULL
    beq :+
    lda #0
    sta a_t,x
:   rts
.endproc

; can actor X stand at nx, ny? Moves it there; carry set if not
.proc try_step
    ldy a_type,x
    lda nx              ; the edges of the screen
    cmp edge_r,y
    bcs no
    lda ny
    cmp #MAP_TOP - 10
    bcc no
    cmp edge_b,y
    bcs no
    cpy #A_GULL         ; gulls and smoke fly over everything
    beq yes
    cpy #A_POOF
    beq yes
    cpy #A_SHRIMP
    beq shrimp
    lda nx              ; the four corners of its feet
    clc
    adc foot_l,y
    sta tmp+1
    lda nx
    clc
    adc foot_r,y
    sta tmp+2
    lda ny
    clc
    adc foot_t,y
    sta tmp
    jsr two_corners
    bcs no
    ldy a_type,x
    lda ny
    clc
    adc foot_b,y
    sta tmp
    jsr two_corners
    bcs no
yes:
    lda nx
    sta a_x,x
    lda ny
    sta a_y,x
    clc
    rts
no:
    sec
    rts
shrimp:
    stx tmp+7           ; only in the slime
    lda nx
    clc
    adc #8
    tax
    lda ny
    clc
    adc #12
    tay
    jsr cell_at
    jsr cell_flags
    ldx tmp+7
    and #F_TOXIC
    bne yes
    sec
    rts
.endproc

; carry set if (tmp+1, tmp) or (tmp+2, tmp) is solid; X kept
.proc two_corners
    stx tmp+7
    ldx tmp+1
    ldy tmp
    jsr solid_at
    bcs out
    ldx tmp+2
    ldy tmp
    jsr solid_at
out:
    ldx tmp+7
    rts
.endproc

;               -    RAT GULL DIG  SHRIMP ALIEN TRAMP POOF
foot_l: .byte   0,   2,   2,   2,   2,    3,    3,    0,    0
foot_r: .byte   0,  13,  13,  29,  13,   12,   12,   15,    0
foot_t: .byte   0,  10,  10,  18,  10,    8,    8,    0,    0
foot_b: .byte   0,  15,  15,  31,  15,   15,   15,   15,    0
edge_r: .byte   0, 241, 241, 225, 241,  241,  241,  241,    0
edge_b: .byte   0, 225, 225, 209, 225,  225,  225,  225,    0
body_t: .byte   0,   8,   2,   4,   4,    3,    2,    0,    0
body_r: .byte   0,  13,  13,  29,  13,   12,   12,   15,    0

; ab_* = the body of actor X
.proc body_box
    ldy a_type,x
    lda a_x,x
    clc
    adc #2
    sta ab_x0
    lda a_x,x
    clc
    adc body_r,y
    sta ab_x1
    lda a_y,x
    clc
    adc body_t,y
    sec
    sbc a_hop,x
    sta ab_y0
    lda a_y,x
    clc
    adc foot_b,y
    sec
    sbc a_hop,x
    sta ab_y1
    rts
.endproc

; carry set if ab_* and cb_* overlap; X kept
.proc overlap
    lda cb_x1
    cmp ab_x0
    bcc no
    lda ab_x1
    cmp cb_x0
    bcc no
    lda cb_y1
    cmp ab_y0
    bcc no
    lda ab_y1
    cmp cb_y0
    bcc no
    sec
    rts
no:
    clc
    rts
.endproc

; ---------------------------------------------------------------- hitting and touching

.proc hit_by_swing
    lda hb_x1
    bne :+
    rts
:   lda a_hit,x
    cmp swing_id
    bne :+
    rts
:   jsr body_box
    lda hb_x0
    sta cb_x0
    lda hb_y0
    sta cb_y0
    lda hb_x1
    sta cb_x1
    lda hb_y1
    sta cb_y1
    jsr overlap
    bcs :+
    rts
:   lda swing_id
    sta a_hit,x
    ldy a_type,x
    lda en_hp,y
    bne hurt
    jsr sayi            ; the tramp
    .byte "TRAMP: OI! WATCH IT!", 0
    rts
hurt:
    lda #SFX_HIT
    jsr sfx
    lda #12
    sta a_flash,x
    jsr hit_damage
    sta tmp+2
    lda a_hp,x
    sec
    sbc tmp+2
    sta a_hp,x
    beq dead
    bcc dead
    ldy pdir            ; pushed back
    lda push_dx,y
    sta a_dx,x
    lda push_dy,y
    sta a_dy,x
    lda #6
    sta tmp+3
:   lda a_x,x
    clc
    adc a_dx,x
    sta nx
    lda a_y,x
    clc
    adc a_dy,x
    sta ny
    jsr try_step
    bcs :+
    dec tmp+3
    bne :-
:   lda #0
    sta a_t,x
    rts
dead:
    lda a_type,x
    cmp #A_EXCAVATOR
    bne :+
    jsr drop_motor
    ldx act_i
:   lda #A_POOF
    sta a_type,x
    lda #16
    sta a_t,x
    lda #0
    sta a_hop,x
    lda a_type,x
    lda #SFX_KILL
    jmp sfx
.endproc
push_dx: .byte 0, 0, $FF, 1
push_dy: .byte 1, $FF, 0, 0

; the beaten excavator leaves its motor on free ground under it
.proc drop_motor
    stx dm_act
    lda #T_ITEM + I_MOTOR
    ldy #0
    jsr drop_near
    ldx #NUM_ROM_PHOTOS     ; and its photo, until you have it
    lda bit_mask,x
    and photos
    bne :+
    lda #T_ITEM + I_PHOTO
    ldy #0
    jsr drop_near
    jsr sayi
    .byte "IT DROPPED A MOTOR AND A PHOTO", 0
    ldx dm_act
    rts
:   jsr sayi
    .byte "THE DIGGER DROPPED A MOTOR!", 0
    ldx dm_act
    rts
.endproc

; put cell A on the first free ground under actor dm_act; carry set
; if it found some. Y = where in drop_ox to start (0 the excavator, 4
; flying junk)
.proc drop_near
    sta dm_what
    lda drop_end,y
    sta dm_end
loop:
    sty dm_i
    ldx dm_act
    lda a_x,x
    clc
    adc drop_ox,y
    pha
    lda a_y,x
    clc
    adc drop_oy,y
    tay
    pla
    tax
    jsr cell_at
    bcs no
    cmp #T_GROUND
    beq yes
    cmp #T_GRAVEL
    beq yes
no:
    ldy dm_i
    iny
    cpy dm_end
    bne loop
    clc
    rts
yes:
    lda dm_what
    jsr set_cell
    sec
    rts
.endproc
;                excavator        flying junk
drop_ox:  .byte 8, 24, 8, 24,    8, 8, 8, 24, $F8, 24, $F8
drop_oy:  .byte 20, 20, 28, 28,  12, 28, $FC, 12, 12, 28, 28
drop_end: .byte 4, 0, 0, 0, 11

; actor X touches Junkman?
.proc touch_player
    lda hurt_t
    ora ko
    beq :+
    rts
:   lda a_type,x
    cmp #A_TRAMP
    bne :+
    rts
:   jsr body_box
    lda px
    clc
    adc #3
    sta cb_x0
    adc #9
    sta cb_x1
    lda py
    clc
    adc #3
    sta cb_y0
    adc #12
    sta cb_y1
    jsr overlap
    bcs :+
    rts
:   ldy a_type,x
    cpy #A_GULL
    beq gull
    cpy #A_ALIEN
    beq alien
    lda en_damage,y
    cpy #A_SHRIMP
    bne :+
    pha
    lda #SICK_SECONDS
    sta sick
    pla
:   jsr hurt_player
    ldx act_i           ; back off for a while
    lda #1
    sta a_st,x
    lda #40
    sta a_t,x
    lda #0
    sec
    sbc a_dx,x
    sta a_dx,x
    lda #0
    sec
    sbc a_dy,x
    sta a_dy,x
    ora a_dx,x
    bne :+
    lda #$FF
    sta a_dy,x
:   rts
alien:
    lda #DIZZY_SECONDS
    sta dizzy
    lda #HURT_FRAMES
    sta hurt_t
    jsr knockback
    lda #SFX_DIZZY
    jsr sfx
    jsr sayi
    .byte "AN ALIEN HUGS YOU. DIZZY!", 0
    rts
gull:
    lda a_st,x
    cmp #2
    bne :+
    rts
:   lda carry_n
    beq peck
    lda #I_SHIELD
    jsr has_item
    bcs peck
    jsr random          ; a random piece of junk
:   cmp carry_n
    bcc :+
    sec
    sbc carry_n
    jmp :-
:   tay
    lda carry,y
    sta tmp+2
    tya
    tax
    jsr drop_slot
    ldx act_i
    lda #2              ; off it goes
    sta a_st,x
    lda #0
    sta a_dx,x
    lda #$FF
    sta a_dy,x
    lda #30
    sta hurt_t
    lda #SFX_STEAL
    jsr sfx
    jsr hud_row3
    jsr msg_clear
    jsr stri
    .byte "A GULL STOLE YOUR ", 0
    lda tmp+2
    jsr msg_item
    jsr stri
    .byte "!", 0
    jmp msg_show
peck:
    ldy #A_GULL
    lda en_damage,y
    jsr hurt_player
    ldx act_i
    lda #0              ; and away
    sta a_st,x
    lda #40
    sta a_t,x
    lda a_dx,x
    eor #$FF
    clc
    adc #1
    sta a_dx,x
    lda #$FF
    sta a_dy,x
    rts
.endproc

; ---------------------------------------------------------------- the tramp

; carry set if the tramp is close; act_i = him
.proc tramp_near
    ldx #0
:   lda a_type,x
    cmp #A_TRAMP
    bne :+
    lda #24
    jsr near_player
    bcc :+
    stx act_i
    rts
:   inx
    cpx #MAX_ACT
    bne :--
    clc
    rts
.endproc

.proc tramp_talk
    ldx tramp_i
    lda tramp_lo,x
    sta ptr
    lda tramp_hi,x
    sta ptr+1
    jsr msg_clear
    jsr msg_str
    jsr msg_show
    lda #SFX_MENU
    jsr sfx
    inc tramp_i
    lda tramp_i
    cmp #NUM_TRAMP
    bcc :+
    lda #0
    sta tramp_i
:   rts
.endproc

; ---------------------------------------------------------------- sprites

; draw Junkman, his swing and the others into oam
.proc draw_sprites
    lda #$FF            ; hide all 64 first
    ldx #0
:   sta oam,x
    inx
    inx
    inx
    inx
    bne :-
    stx oam_i
    jsr draw_blink
    lda two_p
    beq others_first
    jsr swap_players
    jsr draw_blink
    jsr swap_players
others_first:
    lda car_away        ; the parked car
    beq :+
    lda driving
    bne :+
    lda car_scr
    cmp scr
    bne :+
    lda car_x
    sta tmp
    lda car_y
    sta tmp+1
    jsr draw_car
:
    lda nmi_count       ; the others in turn first, so crowds flicker
    and #1
    sta first
    ldx #0
loop:
    stx act_i
    txa
    ldy first
    beq :+
    lda #MAX_ACT - 1
    sec
    sbc act_i
:   tax
    jsr draw_actor
    ldx act_i
    inx
    cpx #MAX_ACT
    bne loop
    rts
.endproc

; the player, blinking after a hit
.proc draw_blink
    lda driving
    beq walk
    lda cur_p           ; in the car: the driver in it, the other hidden
    cmp drv_p
    bne :+
    lda px
    pha
    lda py
    pha
    clc
    adc #2
    sta py
    lda px
    clc
    adc #8
    sta px
    lda #0
    sta pdir
    sta pmoving
    jsr draw_player
    pla
    sta py
    sta tmp+1
    pla
    sta px
    sta tmp
    jmp draw_car
:   rts
walk:
    lda hurt_t
    and #4
    bne :+
    jsr draw_player
    lda ko
    bne :+
    jsr draw_weapon
    jmp draw_tags
:   rts
.endproc

; player 1 in palette 0 (pink rabbit), player 2 in palette 2 (grey);
; out cold: upside down
.proc draw_player
    lda ko
    beq up
    lda #SPR_MAN_S0
    sta tmp+2
    lda cur_p
    asl a
    ora #$80
    sta tmp+3
    lda px
    sta tmp
    lda py
    sta tmp+1
    jmp draw16
up:
    lda pdir
    asl a
    tax
    lda pmoving
    beq :+
    lda panim
    lsr a
    lsr a
    lsr a
    and #1
:   sta tmp
    txa
    ora tmp
    tax
    lda man_spr,x
    sta tmp+2
    ldx pdir
    lda cur_p
    asl a
    ora man_flip,x
    sta tmp+3
    lda px
    sta tmp
    lda py
    sta tmp+1
    jsr draw16
    lda swing_t
    bne :+
    rts
:   lda wp_kind
    beq :+
    rts                 ; a weapon: drawn by draw_weapon
:   ldx pdir
fist:
    lda px
    clc
    adc fist_ox,x
    sta tmp
    lda py
    clc
    adc fist_oy,x
    sta tmp+1
    lda #SPR_FIST
    sta tmp+2
    lda cur_p
    asl a
    sta tmp+3
    jmp draw8
.endproc
man_spr:    .byte SPR_MAN_D0, SPR_MAN_D1, SPR_MAN_U0, SPR_MAN_U1
            .byte SPR_MAN_S0, SPR_MAN_S1, SPR_MAN_S0, SPR_MAN_S1
man_flip:   .byte $00, $00, $40, $00
;                 down up    left  right
fist_ox:    .byte 4,   4,    $FB,  13
fist_oy:    .byte 13,  $FD,  6,    6

; actor X
.proc draw_actor
    lda a_type,x
    bne :+
    rts
:   cmp #A_THROWN
    bne :+
    jmp draw_thrown
:   lda a_flash,x
    beq :+
    dec a_flash,x
    lda nmi_count
    and #2
    beq :+
    rts
:   lda a_x,x
    sta tmp
    lda a_y,x
    sec
    sbc a_hop,x
    sta tmp+1
    lda a_face,x
    ldy a_type,x
    ora act_pal,y
    sta tmp+3
    lda a_anim,x        ; walking frame
    cpy #A_GULL
    bne :+
    lda nmi_count       ; gulls flap all the time
:   lsr a
    lsr a
    lsr a
    and #1
    beq :+
    lda act_spr1,y
    jmp :++
:   lda act_spr0,y
:   sta tmp+2
    cpy #A_EXCAVATOR
    beq big
    jmp draw16
big:
    lda tmp+3           ; 4 sprites of 16x16; flipped: swap left and right
    and #$40
    beq :+
    lda tmp+2
    clc
    adc #4
    sta tmp+2
    jsr draw16          ; TR picture on the left
    lda tmp
    clc
    adc #16
    sta tmp
    lda tmp+2
    sec
    sbc #4
    sta tmp+2
    jsr draw16
    lda tmp
    sec
    sbc #16
    sta tmp
    lda tmp+1
    clc
    adc #16
    sta tmp+1
    lda tmp+2
    clc
    adc #12
    sta tmp+2
    jsr draw16
    lda tmp
    clc
    adc #16
    sta tmp
    lda tmp+2
    sec
    sbc #4
    sta tmp+2
    jmp draw16
:   jsr draw16          ; TL, TR, BL, BR
    lda tmp
    clc
    adc #16
    sta tmp
    lda tmp+2
    clc
    adc #4
    sta tmp+2
    jsr draw16
    lda tmp
    sec
    sbc #16
    sta tmp
    lda tmp+1
    clc
    adc #16
    sta tmp+1
    lda tmp+2
    clc
    adc #4
    sta tmp+2
    jsr draw16
    lda tmp
    clc
    adc #16
    sta tmp
    lda tmp+2
    clc
    adc #4
    sta tmp+2
    jmp draw16
.endproc
;              -  RAT          GULL          DIG              SHRIMP          ALIEN          TRAMP          POOF
act_spr0: .byte 0, SPR_RAT0,    SPR_GULL0,    SPR_DIG0_TL,     SPR_SHRIMP0,    SPR_ALIEN0,    SPR_TRAMP0,    SPR_POOF, 0
act_spr1: .byte 0, SPR_RAT1,    SPR_GULL1,    SPR_DIG1_TL,     SPR_SHRIMP1,    SPR_ALIEN1,    SPR_TRAMP1,    SPR_POOF, 0
act_pal:  .byte 0, 1,           2,            1,               3,              3,             2,             2, 0

; a 16x16 sprite: tmp = x, tmp+1 = y, tmp+2 = first tile, tmp+3 = attributes
; ($40 = mirrored). X kept
.proc draw16
    stx tmp+7
    ldx oam_i
    cpx #256 - 16 + 1   ; no room
    bcs full
    lda tmp+1
    cmp #232
    bcs off
    sec
    sbc #1
    sta tmp+4           ; sprite y is one line early
    lda tmp+3           ; tile order: TL TR BL BR, mirrored, upside down
    and #$C0
    lsr a
    lsr a
    lsr a
    lsr a
    tay
    lda tmp+4
    sta oam,x
    sta oam+4,x
    clc
    adc #8
    sta oam+8,x
    sta oam+12,x
    lda tmp+2
    clc
    adc order,y
    sta oam+1,x
    lda tmp+2
    clc
    adc order+1,y
    sta oam+5,x
    lda tmp+2
    clc
    adc order+2,y
    sta oam+9,x
    lda tmp+2
    clc
    adc order+3,y
    sta oam+13,x
    lda tmp+3
    sta oam+2,x
    sta oam+6,x
    sta oam+10,x
    sta oam+14,x
    lda tmp
    sta oam+3,x
    sta oam+11,x
    clc
    adc #8
    bcc :+
    lda #$FF            ; off the right edge: hide the right half
    sta oam+4,x
    sta oam+12,x
:   sta oam+7,x
    sta oam+15,x
    txa
    clc
    adc #16
    sta oam_i
off:
full:
    ldx tmp+7
    rts
order: .byte 0, 1, 2, 3, 1, 0, 3, 2, 2, 3, 0, 1, 3, 2, 1, 0
.endproc

; an 8x8 sprite, same as draw16
.proc draw8
    ldx oam_i
    cpx #256 - 4 + 1
    bcs :+
    lda tmp+1
    cmp #232
    bcs :+
    sec
    sbc #1
    sta oam,x
    lda tmp+2
    sta oam+1,x
    lda tmp+3
    sta oam+2,x
    lda tmp
    sta oam+3,x
    inx
    inx
    inx
    inx
    stx oam_i
:   rts
.endproc

; ---------------------------------------------------------------- junk as sprites

.segment "BSS"
qx:   .res 1
qy:   .res 1
qa:   .res 1
wq_i: .res 1
wd_i: .res 1
tg_n: .res 1
tg_t: .res 4
.segment "CODE"

; item A as a 16x16 sprite at tmp, tmp+1. Y = the picture: 0 as drawn,
; 1 standing up, 2 lying down. tmp+3 = $40 mirrored, $80 upside down (its
; palette is added). X kept
.proc draw_item
    stx qj
    tax
    lda item_spal,x
    ora tmp+3
    sta qa
    cpy #1
    beq vert
    cpy #2
    beq horiz
    lda item_st0,x
    sta qt
    lda item_st1,x
    sta qt+1
    lda item_st2,x
    sta qt+2
    lda item_st3,x
    sta qt+3
    jmp go
vert:
    lda item_vt0,x
    sta qt
    lda item_vt1,x
    sta qt+1
    lda item_vt2,x
    sta qt+2
    lda item_vt3,x
    sta qt+3
    jmp go
horiz:
    lda item_ht0,x
    sta qt
    lda item_ht1,x
    sta qt+1
    lda item_ht2,x
    sta qt+2
    lda item_ht3,x
    sta qt+3
go:
    jsr draw_q16
    ldx qj
    rts
.endproc

; the 4 tiles qt (TL TR BL BR, $FF = none) at tmp, tmp+1 with attributes
; qa (mirrored / upside down swap the quarters)
.proc draw_q16
    lda tmp
    sta qx
    lda tmp+1
    sta qy
    lda qa
    sta tmp+3
    ldy #0
loop:
    sty wq_i
    lda qt,y
    cmp #$FF
    beq next
    sta tmp+2
    tya                 ; x: right quarters +8 (swapped when mirrored)
    and #1
    asl a
    asl a
    asl a
    sta qswap
    lda qa
    and #$40
    beq :+
    lda qswap
    eor #8
    sta qswap
:   lda qx
    clc
    adc qswap
    bcs next            ; off the right edge
    sta tmp
    tya                 ; y: bottom quarters +8
    and #2
    asl a
    asl a
    sta qswap
    lda qa
    and #$80
    beq :+
    lda qswap
    eor #8
    sta qswap
:   lda qy
    clc
    adc qswap
    bcs next
    sta tmp+1
    jsr draw8
next:
    ldy wq_i
    iny
    cpy #4
    bne loop
    lda qx
    sta tmp
    lda qy
    sta tmp+1
    rts
.endproc

; flying junk X
.proc draw_thrown
    lda a_x,x
    sta tmp
    lda a_y,x
    sec
    sbc a_hop,x
    sta tmp+1
    lda #0
    sta tmp+3
    lda a_hp,x
    ldy #0
    jmp draw_item
.endproc

; A = pixel A + offset Y (a signed byte); carry set if it went off the
; screen
.proc add_off
    sty qswap
    cpy #$80
    bcs neg
    clc
    adc qswap
    rts                 ; adding: a carry means it ran over
neg:
    clc
    adc qswap
    bcs :+
    sec                 ; taking away: no carry means it ran under
    rts
:   clc
    rts
.endproc

; the weapon you made, from its parts: beside you, or out in front when
; you swing
.proc draw_weapon
    lda wp_kind
    bne :+
    rts
:   ldx pdir
    lda swing_t
    bne swing
    ldx #4              ; at rest: beside you
    lda pdir
    cmp #DIR_LEFT
    bne swing
    ldx #5
swing:
    stx wd_i
    lda px              ; the shaft
    ldy wsh_x,x
    jsr add_off
    bcs head
    sta tmp
    lda py
    ldy wsh_y,x
    jsr add_off
    bcs head
    sta tmp+1
    lda wp_flip,x
    sta tmp+3
    ldy wsh_pic,x
    lda wp_shaft
    jsr draw_item
    lda wp_kind         ; the better one: its extra on the shaft
    cmp #2
    bne head
    lda wp_extra
    cmp #$FF
    beq head
    ldy #0
    jsr draw_item
head:
    ldx wd_i
    lda px
    ldy whd_x,x
    jsr add_off
    bcs done
    sta tmp
    lda py
    ldy whd_y,x
    jsr add_off
    bcs done
    sta tmp+1
    lda wp_flip,x
    sta tmp+3
    lda wp_head
    ldy #0
    jmp draw_item
done:
    rts
.endproc
;              down  up    left  right rest  rest (facing left)
wsh_x:   .byte 0,    0,    $F4,  12,   11,   $F5
wsh_y:   .byte 12,   $F4,  4,    4,    $FD,  $FD
whd_x:   .byte 0,    0,    $E8,  24,   11,   $F5
whd_y:   .byte 24,   $E8,  4,    4,    $F1,  $F1
wsh_pic: .byte 1,    1,    2,    2,    1,    1
wp_flip: .byte $80,  0,    $40,  0,    0,    0

; the tags of the junk or build spot under you or in front of you: its
; shapes and grades (O3 = very round), over it
.proc draw_tags
    lda swing_t
    beq :+
    rts
:   lda px              ; under your feet first
    clc
    adc #8
    tax
    lda py
    clc
    adc #12
    tay
    jsr cell_at
    bcs front
    cmp #T_ITEM
    bcs got
front:
    ldx pdir
    lda px
    clc
    adc look_x,x
    pha
    lda py
    clc
    adc look_y,x
    tay
    pla
    tax
    jsr cell_at
    bcs none
    cmp #T_ITEM
    bcs got
none:
    rts
got:
    stx qj              ; the cell
    ldx #0
    stx tg_n
    cmp #$80
    bcs spot
    sec
    sbc #T_ITEM
    tay
    lda item_s1,y
    cmp #$FF
    beq none            ; not junk you build with
    lda item_g1,y
    ldx item_s1,y
    jsr add_tag
    lda item_s2,y
    cmp #$FF
    beq show
    lda item_g2,y
    ldx item_s2,y
    jsr add_tag
    jmp show
spot:
    and #$7F
    tax
    lda sock_build,x    ; the car is out
    and car_away
    beq :+
    rts
:   ldy sock_item,x
    lda #0
    cpy #$FF
    beq :+
    lda sock_shape,x
    jsr grade_of
:   pha
    lda sock_shape,x
    tax
    pla
    jsr add_tag
show:
    lda qj              ; above the cell (below it on the top row)
    and #$0F
    asl a
    asl a
    asl a
    asl a
    ldx tg_n
    cpx #4
    bne :+
    sec
    sbc #8
    bcs :+
    lda #0
:   sta tmp
    lda qj
    and #$F0
    bne :+
    lda #MAP_TOP + 17
    bne :++
:   clc
    adc #MAP_TOP - 9
:   sta tmp+1
    lda #2
    sta tmp+3
    ldx #0
:   lda tg_t,x
    sta tmp+2
    stx qswap
    jsr draw8
    ldx qswap
    lda tmp
    clc
    adc #8
    bcs :+
    sta tmp
    inx
    cpx tg_n
    bne :-
:   rts
.endproc

; add the tag of shape X, grade A (0: "-") to tg_t; Y kept
.proc add_tag
    sty qa
    pha
    ldy tg_n
    lda shape_tag_spr,x
    sta tg_t,y
    pla
    bne :+
    lda #SPR_TAG_45
    bne :++
:   clc
    adc #SPR_TAG_49 - 1
:   sta tg_t+1,y
    iny
    iny
    sty tg_n
    ldy qa
    rts
.endproc
