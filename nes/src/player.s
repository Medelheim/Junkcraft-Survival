; Junkman: walking, the edges of the screen, fuel and chicken, hearts,
; slime and mould, picking up junk and hitting things.
;
; px, py is the top left of his 16x16 sprite. He collides with his feet:
; x+3 to x+12, y+8 to y+15.

FEET_L = 3
FEET_R = 12
FEET_T = 8
FEET_B = 15

.segment "BSS"
step_dx: .res 1
step_dy: .res 1
got:     .res 1         ; the junk just picked up
ex_scr:  .res 1
ex_x:    .res 1
ex_y:    .res 1
ex_i:    .res 1

.segment "CODE"

.proc new_game
    lda #CHICKEN_START
    sta chicken
    lda #0
    sta coins
    sta memories
    sta quests
    sta shovel
    sta photos
    sta tramp_i
    sta cur_p
    sta driving
    sta car_away
    sta sh_saved
    lda #$FF            ; the build sites are empty
    ldx #31
:   sta sock_item,x
    dex
    bpl :-
    lda #<fresh_player
    sta both_fn
    lda #>fresh_player
    sta both_fn+1
    jsr for_both
    jsr new_junk
    lda #$FF
    sta map_scr
    lda #START_SCREEN
    sta scr
    lda #START_X
    sta px
    lda #START_Y
    sta py
    jsr place_other
    jmp enter_world
.endproc

; full hearts and fuel, nothing wrong (for_both)
.proc fresh_player
    lda #FUEL_MAX
    sta fuel
    lda cur_p           ; player 1 swings even numbers, player 2 odd
    sta swing_id
    lda #DIR_DOWN
    sta pdir
    lda #0
    sta carry_n
    sta wp_kind
    ; on into revive
.endproc
; full hearts, no sickness, not swinging (for_both)
.proc revive
    lda #HP_MAX
    sta hp
    lda #0
    sta sick
    sta dizzy
    sta greasy
    sta swing_t
    sta hurt_t
    sta toxic_t
    sta ko
    sta hb_x1
    sta pmoving
    rts
.endproc

; 2 players: put the other one next to the one in px, py (16 pixels to
; the right or left if there is room on screen scr, else on the same spot)
.proc place_other
    lda py
    sta ex_y
    sta p2_save + (py - px)
    lda px
    sta p2_save
    lda pdir
    sta p2_save + (pdir - px)
    lda px
    cmp #224
    bcs left
    adc #16
    sta ex_x
    lda scr
    jsr feet_free
    bcs left
    lda ex_x
    sta p2_save
    rts
left:
    lda px
    cmp #16
    bcc done
    sbc #16
    sta ex_x
    lda scr
    jsr feet_free
    bcs done
    lda ex_x
    sta p2_save
done:
    rts
.endproc

; carry clear if all four corners of the feet at ex_x, ex_y are free on
; screen A (from the ROM map)
.proc feet_free
    sta ex_scr
    ldy #3
:   sty ex_i
    lda ex_x
    clc
    adc corner_x,y
    tax
    lda ex_y
    clc
    adc corner_y,y
    tay
    lda ex_scr
    jsr rom_solid
    bcs no
    ldy ex_i
    dey
    bpl :-
    clc
no:
    rts
.endproc

; load screen scr and play on it
.proc enter_world
    lda #ST_PLAY
    sta state
    jsr screen_msg
    jmp load_screen
.endproc

; back to the world after a menu: same screen, same others
.proc back_to_world
    lda #ST_PLAY
    sta state
    jsr screen_msg
    jsr draw_screen
    lda q_late          ; quests done in the menu
    beq :+
    ldx #0
    stx q_late
    jmp quest_news
:   rts
.endproc

.proc play_frame
    lda cur_p           ; back from a menu player 2 opened: player 1 in px...
    beq :+
    jsr swap_players
:   lda pad_new
    and #PAD_START
    beq :+
    jmp pause_game
:   lda #0
    sta moved
    lda two_p
    beq solo
    lda pad1            ; 2 players: each on their own pad
    sta pad
    lda pad1_new
    sta pad_new
    jsr player_turn
    lda moved
    bne done
    lda state
    cmp #ST_PLAY
    bne done
    lda pad2
    sta pad
    lda pad2_new
    sta pad_new
    jsr swap_players
    jsr player_turn
    lda state           ; player 2 opened a menu: it shows player 2's junk
    cmp #ST_PLAY
    bne done
    jsr swap_players
    jmp both
solo:
    jsr player_turn
both:
    lda moved           ; walked into another screen: it was drawn
    bne done
    lda state           ; a menu, or passed out
    cmp #ST_PLAY
    bne done
    jsr actors_update
    lda state
    cmp #ST_PLAY
    bne done
    jsr hud_update
    jsr draw_sprites
done:
    rts
.endproc

; one player's frame: eat, act, walk, timers, slime, the swing.
; Out cold: only the timers.
.proc player_turn
    lda driving
    beq :++
    lda cur_p           ; in the car: the driver drives, the other rides
    cmp drv_p
    beq :+
    rts
:   jmp car_turn
:   lda ko
    beq :+
    jmp timers
:   lda pad_new
    and #PAD_SELECT
    beq :+
    jmp enter_tarp
:   lda pad_new
    and #PAD_B
    beq :+
    jsr throw
:   lda pad_new
    and #PAD_A
    beq :+
    jsr action
    lda state           ; the action may have opened a menu
    cmp #ST_PLAY
    bne done
:   jsr player_move
    lda moved
    bne done
    jsr timers
    jsr hazards
    lda state           ; passed out in the slime
    cmp #ST_PLAY
    bne done
    jsr door_check
    lda moved
    bne done
    jmp swing_box
done:
    rts
.endproc

; ---------------------------------------------------------------- walking

.proc player_move
    lda #0
    sta step_dx
    sta step_dy
    lda pad
    ldx dizzy           ; dizzy: the d-pad is backwards
    beq :+
    jsr swap_pad
:   sta tmp
    lsr a               ; right
    bcc :+
    inc step_dx
:   lsr a               ; left
    bcc :+
    dec step_dx
:   lsr a               ; down
    bcc :+
    inc step_dy
:   lsr a               ; up
    bcc :+
    dec step_dy
:   lda step_dx
    ora step_dy
    bne moving
    sta pmoving
    rts
moving:
    lda #1
    sta pmoving
    inc panim
    lda swing_t         ; keep facing the way you hit
    bne speed
    lda step_dy
    beq :++
    bmi :+
    lda #DIR_DOWN
    sta pdir
    beq :++
:   lda #DIR_UP
    sta pdir
:   lda step_dx
    beq speed
    bmi :+
    lda #DIR_RIGHT
    sta pdir
    bne speed
:   lda #DIR_LEFT
    sta pdir
speed:
    lda #SPEED
    ldx fuel
    bne :+
    lda #SPEED_TIRED
:   ldx greasy
    beq :+
    lda #SPEED_GREASY
:   ldx carry_n         ; a heavy load: a little slower, never stuck
    cpx #HEAVY_LOAD
    bcc :+
    sec
    sbc #HEAVY_SLOW
:   ldx toxic_t         ; wading through slime
    beq :+
    lsr a
:   clc
    adc pacc
    sta pacc
    lsr a
    lsr a
    lsr a
    lsr a
    sta tmp+1           ; whole pixels this frame
    lda pacc
    and #$0F
    sta pacc
    lda tmp+1
    beq fuel_use
steps:
    jsr step_x
    lda moved
    bne done
    jsr step_y
    lda moved
    bne done
    dec tmp+1
    bne steps
fuel_use:
    inc fuel_t
    lda fuel_t
    ldx sick
    bne :+
    cmp #FUEL_WALK
    bcc done
    bcs burn
:   cmp #FUEL_SICK
    bcc done
burn:
    lda #0
    sta fuel_t
    lda fuel
    beq done
    dec fuel
    jsr hud_row1
done:
    rts
.endproc

; A = pad -> A with up/down and left/right swapped
.proc swap_pad
    tax
    and #$F0
    sta tmp+7
    txa
    and #PAD_UP | PAD_LEFT
    lsr a
    ora tmp+7
    sta tmp+7
    txa
    and #PAD_DOWN | PAD_RIGHT
    asl a
    ora tmp+7
    rts
.endproc

.proc step_x
    lda step_dx
    bne :+
    rts
:   bmi left
    lda px
    cmp #240
    bcc :+
    jmp exit_e
:   clc
    adc #FEET_R + 1
    tax
    jmp try
left:
    lda px
    bne :+
    jmp exit_w
:   clc
    adc #FEET_L - 1
    tax
try:
    lda py
    clc
    adc #FEET_T
    tay
    jsr solid_at
    bcs blocked
    lda py
    clc
    adc #FEET_B
    tay
    jsr solid_at
    bcs blocked
    lda px
    clc
    adc step_dx
    sta px
blocked:
    rts
.endproc

.proc step_y
    lda step_dy
    bne :+
    rts
:   bmi up
    lda py
    clc
    adc #FEET_B + 1
    cmp #MAP_TOP + MAP_H * 16
    bcc :+
    jmp exit_s
:   tay
    jmp try
up:
    lda py
    clc
    adc #FEET_T - 1
    cmp #MAP_TOP
    bcs :+
    jmp exit_n
:   tay
try:
    lda px
    clc
    adc #FEET_L
    tax
    jsr solid_at
    bcs blocked
    lda px
    clc
    adc #FEET_R
    tax
    jsr solid_at
    bcs blocked
    lda py
    clc
    adc step_dy
    sta py
blocked:
    rts
.endproc

; ---------------------------------------------------------------- the edges

.proc exit_e
    ldx scr
    lda scr_e,x
    ldx #0
    ldy py
    jmp exit_to
.endproc

.proc exit_w
    ldx scr
    lda scr_w,x
    ldx #240
    ldy py
    jmp exit_to
.endproc

.proc exit_n
    ldx scr
    lda scr_n,x
    ldx px
    ldy #MAP_TOP + MAP_H * 16 - 16
    jmp exit_to
.endproc

.proc exit_s
    ldx scr
    lda scr_s,x
    ldx px
    ldy #MAP_TOP - FEET_T
    jmp exit_to
.endproc

; A = the screen next to this one ($FF = none), X, Y = where you arrive
.proc exit_to
    cmp #$FF
    beq no
    stx ex_x
    sty ex_y
    pha
    jsr feet_free
    pla
    bcs no
go:                     ; (A = the screen, ex_x, ex_y: the car and doors come in here)
    sta scr
    lda ex_x
    sta px
    sta p2_save         ; the other one comes along, to the same spot
    lda ex_y
    sta py
    sta p2_save + (py - px)
    lda #0
    sta swing_t
    sta hb_x1
    sta p2_save + (swing_t - px)
    sta p2_save + (hb_x1 - px)
    sta p2_save + (toxic_t - px)
    jsr hud_row1
    jsr hud_row3
    jsr enter_world
    lda #1              ; tells player_move to stop: this screen is new
    sta moved
no:
    rts
.endproc
corner_x: .byte FEET_L, FEET_R, FEET_L, FEET_R
corner_y: .byte FEET_T, FEET_T, FEET_B, FEET_B

; ---------------------------------------------------------------- timers and hazards

.proc timers
    lda swing_t
    beq :+
    dec swing_t
:   lda hurt_t
    beq :+
    dec hurt_t
:   inc sec_t
    lda sec_t
    cmp #60
    bcc done
    lda #0
    sta sec_t
    lda ko
    beq :+
    dec ko
    bne :+
    lda #(HP_MAX + 1) / 2   ; up again, with half the hearts
    sta hp
    lda #HURT_FRAMES
    sta hurt_t
    jsr hud_row1
:   lda sick
    beq :+
    dec sick
:   lda dizzy
    beq :+
    dec dizzy
:   lda greasy
    beq done
    dec greasy
done:
    rts
.endproc

; slime under your feet hurts and makes you sick; mould makes you sick
.proc hazards
    lda px
    clc
    adc #8
    tax
    lda py
    clc
    adc #12
    tay
    jsr cell_at
    jsr cell_flags
    sta tmp
    and #F_TOXIC
    beq dry
    lda toxic_t
    bne :+
    lda #SFX_SPLASH
    jsr sfx
:   inc toxic_t
    lda #SICK_SECONDS
    sta sick
    lda toxic_t
    cmp #TOXIC_FRAMES
    bcc mould
    lda #1
    sta toxic_t
    lda #1
    ldx #$FF
    jsr hurt_player
    jmp mould
dry:
    lda #0
    sta toxic_t
mould:
    lda tmp
    and #F_MOULD
    beq done
    lda sick
    bne :+
    jsr sayi
    .byte "MOULD! YOU FEEL SICK.", 0
:   lda #SICK_SECONDS
    sta sick
done:
    rts
.endproc

; lose A hearts. X = the actor that did it (pushed away from it), $FF = none
.proc hurt_player
    sta tmp+2
    lda hurt_t
    bne done
    lda #I_SHIELD       ; a shield takes one off
    jsr has_item
    bcc :+
    dec tmp+2
    beq done
:   lda #HURT_FRAMES
    sta hurt_t
    lda #SFX_HURT
    jsr sfx
    cpx #$FF
    beq :+
    jsr knockback
:   lda hp
    sec
    sbc tmp+2
    bcs :+
    lda #0
:   sta hp
    jsr hud_row1
    lda hp
    bne done
    lda two_p
    beq out
    lda #KO_SECONDS     ; 2 players: out cold for a while
    sta ko
    lda #0
    sta swing_t
    sta hb_x1
    sta dizzy
    sta sec_t
    lda p2_save + (ko - px)
    bne out             ; both out cold: the team passes out
    jsr msg_clear
    jsr stri
    .byte "PLAYER ", 0
    lda cur_p
    clc
    adc #'1'
    ldx msg_i
    sta msg_buf,x
    inc msg_i
    jsr stri
    .byte " IS OUT COLD!", 0
    jmp msg_show
out:
    jmp pass_out
done:
    rts
.endproc

; push Junkman 12 pixels away from actor X
.proc knockback
    lda #0
    sta step_dx
    sta step_dy
    lda a_x,x
    cmp px
    beq :++
    bcs :+
    inc step_dx
    bne :++
:   dec step_dx
:   lda a_y,x
    cmp py
    beq :++
    bcs :+
    inc step_dy
    bne :++
:   dec step_dy
:   lda #12
    sta tmp+3
:   lda px              ; not off the screen
    cmp #2
    bcc stop
    cmp #238
    bcs stop
    lda py
    cmp #MAP_TOP - FEET_T + 2
    bcc stop
    cmp #MAP_TOP + MAP_H * 16 - 18
    bcs stop
    jsr step_x
    jsr step_y
    dec tmp+3
    bne :-
stop:
    rts
.endproc

; carry set if you carry item A; X, Y kept
.proc has_item
    sty tmp+7
    ldy carry_n
    beq no
:   dey
    cmp carry,y
    beq yes
    cpy #0
    bne :-
no:
    ldy tmp+7
    clc
    rts
yes:
    ldy tmp+7
    sec
    rts
.endproc

; take carry slot X out of the list
.proc drop_slot
:   cpx carry_n
    bcs :+
    lda carry+1,x
    sta carry,x
    inx
    bne :-
:   dec carry_n
    rts
.endproc

; ---------------------------------------------------------------- chicken

.proc eat_chicken
    lda chicken
    bne :+
    lda #SFX_DENY
    jsr sfx
    jsr sayi
    .byte "NO CHICKEN LEFT.", 0
    rts
:   dec chicken
    lda fuel
    clc
    adc #CHICKEN_FUEL
    bcs full
    cmp #FUEL_MAX
    bcc :+
full:
    lda #FUEL_MAX
:   sta fuel
    lda #GREASY_SECONDS
    sta greasy
    lda #0
    sta sick
    lda #SFX_EAT
    jsr sfx
    jsr hud_row1
    jsr hud_row3
    jsr sayi
    .byte "MMM. GREASY POWER!", 0
    rts
.endproc

; ---------------------------------------------------------------- A

; pick up, trade, sleep, talk, or hit
.proc action
    lda swing_t
    beq :+
    rts
:   lda px              ; under your feet
    clc
    adc #8
    tax
    lda py
    clc
    adc #12
    tay
    jsr use_cell
    bcc :+
    rts
:   ldx pdir            ; in front of you
    lda px
    clc
    adc look_x,x
    tay
    lda py
    clc
    adc look_y,x
    sta tmp
    tya
    tax
    ldy tmp
    jsr use_cell
    bcc :+
    rts
:   jsr car_near        ; nothing there. The parked car?
    bcc :+
    jmp get_in
:   lda px              ; the tramp, if he is close
    sta tgt_x
    lda py
    sta tgt_y
    jsr tramp_near
    bcc swing
    jmp tramp_talk
swing:
    lda #SWING_FRAMES
    sta swing_t
    lda swing_id        ; a new swing: +2 keeps the player's odd or even
    clc
    adc #2
    cmp #$FF            ; $FF means "not hit yet" (a_hit)
    bne :+
    lda #1
:   sta swing_id
    lda fuel
    beq :+
    sec
    sbc #FUEL_SWING
    bcs :+
    lda #0
:   sta fuel
    jsr hud_row1
    lda #SFX_SWING
    jsr sfx
    ldx pdir            ; a barricade in front?
    lda px
    clc
    adc look_x,x
    tay
    lda py
    clc
    adc look_y,x
    sta tmp
    tya
    tax
    ldy tmp
    jsr cell_at
    bcs :+
    cmp #T_ITEM + I_BARRICADE
    bne :+
    lda wp_kind
    cmp #2
    bne weak
    stx tmp+3
    jsr mark_picked
    ldx tmp+3
    lda #T_GROUND
    jsr set_cell
    lda #SFX_KILL
    jsr sfx
    jsr sayi
    .byte "CRASH! THE BARRICADE BREAKS.", 0
:   rts
weak:
    jsr sayi
    .byte "TOO TOUGH. A BETTER WEAPON?", 0
    rts
.endproc
look_x: .byte 8, 8, $FC, 20
look_y: .byte 22, 2, 12, 12

; do what cell at pixel X, Y offers: junk, a build spot, the shop, the
; mattress, the parked car. carry set if something happened
.proc use_cell
    jsr cell_at
    bcs no
    cmp #$80
    bcc :+
    jmp use_socket
:   cmp #T_ITEM
    bcc :+
    jmp pick_up
:   jsr cell_flags
    tay
    and #F_SHOP
    beq :+
    jsr enter_shop
    sec
    rts
:   tya
    and #F_BED
    beq :+
    jsr enter_bed
    sec
    rts
:
no:
    clc
    rts
.endproc

; pick up the junk A in cell X (or open it, dig it ...); carry set
.proc pick_up
    sec
    sbc #T_ITEM
    sta got
    stx tmp+3
    cmp #I_CHICKEN
    bne photo
    lda chicken
    cmp #CHICKEN_MAX
    bcc :+
    jsr sayi
    .byte "NO ROOM FOR MORE CHICKEN.", 0
    sec
    rts
:   inc chicken
    jsr take
    jsr hud_row3
    jsr sayi
    .byte "A BUCKET OF CHICKEN!", 0
    sec
    rts
photo:
    cmp #I_PHOTO
    bne shov
    lda tmp+3           ; which photo: it is found once, for good
    jsr find_photo
    bcs :+
    ldx #NUM_ROM_PHOTOS ; the one the digger dropped
:   lda bit_mask,x
    ora photos
    sta photos
    jsr take
    jsr show_memory
    sec
    rts
shov:
    cmp #I_SHOVEL
    bne bag
    lda #1
    sta shovel
    jsr take
    jsr sayi
    .byte "A SHOVEL! A ON DIRT MOUNDS.", 0
    sec
    rts
bag:
    cmp #I_BIN_BAG
    bne dig
    ldx #<bag_items
    ldy #>bag_items
    lda #NUM_BAG
    jsr hidden
    jsr msg_clear
    lda got
    cmp #$FF
    bne :+
    jsr stri
    .byte "THE BAG IS EMPTY.", 0
    jmp msg_show
:   jsr stri
    .byte "IN THE BAG: ", 0
    jmp found
dig:
    cmp #I_DIG_SPOT
    beq :+
    jmp barr
:
    lda shovel
    bne :+
    lda #SFX_DENY
    jsr sfx
    jsr sayi
    .byte "A DIRT MOUND. NEEDS A SHOVEL.", 0
    sec
    rts
:   ldx #<dig_items
    ldy #>dig_items
    lda #NUM_DIG
    jsr hidden
    jsr msg_clear
    lda got
    cmp #$FF
    bne :+
    jsr stri
    .byte "YOU DIG. NOTHING THERE.", 0
    jmp msg_show
:   jsr stri
    .byte "YOU DIG UP: ", 0
found:
    lda got
    jsr msg_item
    jsr stri
    .byte " ", 0
    lda got
    jsr msg_shapes
    jsr msg_show
    sec
    rts
barr:
    cmp #I_BARRICADE
    bne junk
    lda wp_kind         ; the better weapon: swing at it
    cmp #2
    bne :+
    clc
    rts
:   jsr sayi
    .byte "A BETTER WEAPON BREAKS THIS.", 0
    sec
    rts
junk:
    lda carry_n
    cmp #CARRY_MAX
    bcc :+
    lda #SFX_DENY
    jsr sfx
    jsr sayi
    .byte "HANDS FULL. B THROWS JUNK.", 0
    sec
    rts
:   tax
    lda got
    sta carry,x
    inc carry_n
    jsr take
    jsr hud_row3
    jsr msg_clear
    jsr stri
    .byte "GOT ", 0
    lda got
    jsr msg_item
    jsr stri
    .byte " ", 0
    lda got
    jsr msg_shapes
    jsr msg_show
    sec
    rts
.endproc

; a bin bag or a dig spot (cell tmp+3) opens: one of the A things in the
; list at X (lo), Y (hi) comes out. got = it, $FF = nothing
.proc hidden
    stx ptr2
    sty ptr2+1
    sta tmp+4
    lda #SFX_PICKUP
    jsr sfx
    ldx tmp+3           ; opened until the garbage truck comes
    jsr mark_picked
    jsr random
:   cmp tmp+4
    bcc :+
    sec
    sbc tmp+4
    jmp :-
:   tay
    lda (ptr2),y
    sta got
    cmp #$FF
    bne :+
    lda #T_GROUND
    bne put
:   clc
    adc #T_ITEM
put:
    ldx tmp+3
    jmp set_cell
.endproc

; the junk in cell tmp+3 is gone from the ground
.proc take
    lda #SFX_PICKUP
    jsr sfx
    ldx tmp+3
    jsr mark_picked
    ldx tmp+3
    lda #T_GROUND
    jmp set_cell
.endproc

; the hit box of the swing (empty when not swinging): a weapon reaches
; further than a punch
.proc swing_box
    lda swing_t
    bne :+
    lda #0
    sta hb_x0
    sta hb_x1
    rts
:   ldy #8              ; a punch, or the weapon's head
    lda wp_kind
    beq :+
    ldy #32
:   sty tmp
    lda pdir
    cmp #DIR_DOWN
    bne up
    jsr box_x_mid
    lda py
    clc
    adc #12
    sta hb_y0
    clc
    adc #4
    adc tmp
    bcc :+
    lda #255
:   sta hb_y1
    rts
up:
    cmp #DIR_UP
    bne left
    jsr box_x_mid
    lda py
    clc
    adc #6
    sta hb_y1
    lda py
    sec
    sbc tmp
    bcs :+
    lda #0
:   sta hb_y0
    rts
left:
    cmp #DIR_LEFT
    bne right
    jsr box_y_mid
    lda px
    clc
    adc #4
    sta hb_x1
    lda px
    sec
    sbc tmp
    bcs :+
    lda #0
:   sta hb_x0
    rts
right:
    jsr box_y_mid
    lda px
    clc
    adc #11
    sta hb_x0
    clc
    adc #5
    adc tmp
    bcc :+
    lda #255
:   sta hb_x1
    rts
.endproc

.proc box_x_mid
    lda px
    clc
    adc #2
    sta hb_x0
    adc #11
    sta hb_x1
    rts
.endproc

.proc box_y_mid
    lda py
    clc
    adc #4
    sta hb_y0
    adc #11
    sta hb_y1
    rts
.endproc

; the damage of a hit: the weapon or a fist; tired hits are weak
.proc hit_damage
    lda fuel
    beq weak
    lda wp_kind
    beq weak
    lda wp_dmg
    rts
weak:
    lda #PUNCH_DAMAGE
    rts
.endproc

; ---------------------------------------------------------------- throwing

; B: the newest thing you carry flies the way you face
.proc throw
    lda swing_t
    bne no
    ldx carry_n
    beq no
    ldy #MAX_ACT - 1    ; a free place among the others
:   lda a_type,y
    beq free
    dey
    bpl :-
no:
    rts
free:
    dex
    lda carry,x
    sta a_hp,y          ; what flies
    jsr drop_slot       ; (Y kept)
    lda #A_THROWN
    sta a_type,y
    lda px
    sta a_x,y
    lda py
    sta a_y,y
    ldx pdir
    lda throw_dx,x
    sta a_dx,y
    lda throw_dy,x
    sta a_dy,y
    lda #THROW_FRAMES
    sta a_t,y
    lda cur_p           ; who threw it
    sta a_hit,y
    lda #0
    sta a_st,y
    sta a_flash,y
    sta a_hop,y
    sta a_face,y
    jsr hud_row3
    lda #SFX_SWING
    jmp sfx
.endproc
throw_dx: .byte 0, 0, $FC, 4
throw_dy: .byte 4, $FC, 0, 0

; give item A to player Y (0 or 1): carry set if they had room
.proc give_item
    sta tmp+6
    cpy cur_p
    bne other
    ldx carry_n
    cpx #CARRY_MAX
    bcs no
    sta carry,x
    inc carry_n
    jsr hud_row3
    sec
    rts
other:
    ldx p2_save + (carry_n - px)
    cpx #CARRY_MAX
    bcs no
    sta p2_save + (carry - px),x
    inc p2_save + (carry_n - px)
    jsr hud_row3
    sec
    rts
no:
    clc
    rts
.endproc
