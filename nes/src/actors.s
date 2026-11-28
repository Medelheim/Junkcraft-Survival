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
    lda a_type,x
    beq next
    cmp #A_POOF
    beq next
    jsr hit_by_swing
    ldx act_i
    lda a_type,x
    beq next
    cmp #A_POOF
    beq next
    jsr touch_player
    ldx act_i
    lda state
    cmp #ST_PLAY
    bne done
    lda two_p           ; and the other player
    beq next
    jsr swap_players
    ldx act_i
    lda a_type,x
    beq :+
    cmp #A_POOF
    beq :+
    jsr hit_by_swing
    ldx act_i
    lda a_type,x
    beq :+
    cmp #A_POOF
    beq :+
    jsr touch_player
:   jsr swap_players
    ldx act_i
    lda state
    cmp #ST_PLAY
    bne done
next:
    ldx act_i
    inx
    cpx #MAX_ACT
    beq done
    jmp loop
done:
    rts
.endproc

; each AI routine ends with jmp ai_done
ai_done = actors_update::after

ai_lo: .lobytes ai_rat-1, ai_gull-1, ai_dig-1, ai_shrimp-1, ai_alien-1, ai_tramp-1, ai_poof-1
ai_hi: .hibytes ai_rat-1, ai_gull-1, ai_dig-1, ai_shrimp-1, ai_alien-1, ai_tramp-1, ai_poof-1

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
foot_l: .byte   0,   2,   2,   2,   2,    3,    3,    0
foot_r: .byte   0,  13,  13,  29,  13,   12,   12,   15
foot_t: .byte   0,  10,  10,  18,  10,    8,    8,    0
foot_b: .byte   0,  15,  15,  31,  15,   15,   15,   15
edge_r: .byte   0, 241, 241, 225, 241,  241,  241,  241
edge_b: .byte   0, 225, 225, 209, 225,  225,  225,  225
body_t: .byte   0,   8,   2,   4,   4,    3,    2,    0
body_r: .byte   0,  13,  13,  29,  13,   12,   12,   15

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
    ldy #0
loop:
    sty tmp+2
    lda a_x,x
    clc
    adc drop_ox,y
    pha
    lda a_y,x
    clc
    adc drop_oy,y
    tay
    pla
    stx tmp+3
    tax
    jsr cell_at
    bcs no
    cmp #T_GROUND
    beq yes
    cmp #T_GRAVEL
    beq yes
no:
    ldx tmp+3
    ldy tmp+2
    iny
    cpy #4
    bne loop
    rts
yes:
    lda #T_ITEM + I_MOTOR
    jsr set_cell
    jsr sayi
    .byte "THE DIGGER DROPPED A MOTOR!", 0
    ldx tmp+3
    rts
.endproc
drop_ox: .byte 8, 24, 8, 24
drop_oy: .byte 20, 20, 28, 28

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
    lda hurt_t
    and #4
    bne :+
    jmp draw_player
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
:   ldx pdir
    lda #I_SPEAR
    jsr has_item
    bcc fist
    lda px
    clc
    adc spear_ox,x
    sta tmp
    lda py
    clc
    adc spear_oy,x
    sta tmp+1
    lda spear_spr,x
    sta tmp+2
    lda spear_attr,x
    sta tmp+3
    jmp draw8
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
spear_ox:   .byte 4,   4,    $F8,  16
spear_oy:   .byte 15,  $F7,  5,    5
spear_spr:  .byte SPR_SPEAR_V, SPR_SPEAR_V, SPR_SPEAR_H, SPR_SPEAR_H
spear_attr: .byte $81, $01, $41, $01
fist_ox:    .byte 4,   4,    $FB,  13
fist_oy:    .byte 13,  $FD,  6,    6

; actor X
.proc draw_actor
    lda a_type,x
    bne :+
    rts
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
act_spr0: .byte 0, SPR_RAT0,    SPR_GULL0,    SPR_DIG0_TL,     SPR_SHRIMP0,    SPR_ALIEN0,    SPR_TRAMP0,    SPR_POOF
act_spr1: .byte 0, SPR_RAT1,    SPR_GULL1,    SPR_DIG1_TL,     SPR_SHRIMP1,    SPR_ALIEN1,    SPR_TRAMP1,    SPR_POOF
act_pal:  .byte 0, 1,           2,            1,               3,              3,             2,             2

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
