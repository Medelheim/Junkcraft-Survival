; Building at the camp: the shelter and the car stand on the camp screen,
; a spot per piece (BUILDS in config.py). A on a spot puts in the best junk
; you carry with that shape; a better one swaps out what is there (it goes
; back in your hands). Each spot shows the piece in it, so the car you see
; is made of the tyres and boxes you found.
; The quests: a shelter, a weapon, a car; when all three are done, the
; better ones open (the small letters of the build grids appear).
;
; A spot's cell in map is $80 + its number (see cell_mt and cell_flags).

.segment "BSS"
sk:      .res 1         ; the spot
sk_slot: .res 1         ; your best piece for it ($FF = none)
sk_g:    .res 1         ; its grade
bs_miss: .res 2         ; per build: first-quest spots still empty
bs_full: .res 2         ; per build: any spot still empty
bs_sum:  .res 2         ; per build: the grades in it
q_old:   .res 1
rv_i:    .res 1
q_add:   .res 1         ; quests to mark done by check_quests (the weapons)
q_late:  .res 1         ; quests done in a menu, told on the way back

.segment "CODE"

; A = shape number, Y = item: A = the item's grade in that shape (0 = none)
.proc grade_of
    cmp item_s1,y
    bne :+
    lda item_g1,y
    rts
:   cmp item_s2,y
    bne :+
    lda item_g2,y
    rts
:   lda #0
    rts
.endproc

; A = shape number: X = the carried slot with the best grade of it ($FF
; none), A = that grade
.proc best_with_shape
    sta tmp+4
    lda #0
    sta tmp+5           ; best grade
    ldx #$FF
    stx tmp+6
    inx
:   cpx carry_n
    bcs done
    ldy carry,x
    lda tmp+4
    jsr grade_of
    cmp tmp+5
    bcc :+
    beq :+
    sta tmp+5
    stx tmp+6
:   inx
    bne :--
done:
    ldx tmp+6
    lda tmp+5
    rts
.endproc

; A on a build spot: A = the cell ($80 + spot), X = its cell index
.proc use_socket
    and #$7F
    sta sk
    tax
    lda sock_shape,x
    jsr best_with_shape
    sta sk_g
    stx sk_slot
    ldx sk
    lda sock_item,x
    cmp #$FF
    bne :+
    jmp empty
:   tay                 ; something is there: is yours better?
    lda sock_shape,x
    jsr grade_of
    cmp sk_g
    bcc :+
    jmp no_better
:
    ldx sk              ; swap: the old piece goes back in your hands
    lda sock_item,x
    pha
    ldy sk_slot
    lda carry,y
    sta sock_item,x
    pla
    sta carry,y
    jmp put_in
empty:
    ldy sk_slot
    cpy #$FF
    bne :+
    jmp need
:
    lda carry,y
    sta sock_item,x
    tya
    tax
    jsr drop_slot
put_in:
    ldx sk              ; draw the piece in its spot
    lda sock_cell,x
    tax
    lda sk
    ora #$80
    jsr set_cell
    lda #SFX_CRAFT
    jsr sfx
    jsr hud_row3
    jsr msg_clear
    jsr build_name
    jsr stri
    .byte ": IN GOES THE ", 0
    ldx sk
    lda sock_item,x
    jsr msg_item
    jsr msg_show
    jsr check_quests
    sec
    rts
need:
    jsr msg_clear       ; nothing to put in
    jsr build_name
    jsr stri
    .byte " NEEDS SOMETHING ", 0
    ldx sk
    ldy sock_shape,x
    lda shape_lo,y
    sta ptr
    lda shape_hi,y
    sta ptr+1
    jsr msg_str
    jsr msg_show
    sec
    rts
no_better:
    ldx sk              ; the finished better car drives
    lda sock_build,x
    beq :+
    lda quests
    and #Q_BCAR
    beq :+
    jmp drive_far
:   jsr msg_clear
    jsr build_name
    jsr stri
    .byte ": ", 0
    ldx sk
    lda sock_item,x
    jsr msg_item
    jsr stri
    .byte " ", 0
    ldx sk
    lda sock_item,x
    jsr msg_shapes
    jsr msg_show
    sec
    rts
.endproc

; append the name of spot sk's build
.proc build_name
    ldx sk
    lda sock_build,x
    beq :+
    jsr stri
    .byte "THE CAR", 0
    rts
:   jsr stri
    .byte "SHELTER", 0
    rts
.endproc

; work out which quests are done; say so when one is new
.proc check_quests
    lda quests
    sta q_old
    ora q_add
    sta quests
    lda #0
    sta q_add
    lda #0
    sta bs_miss
    sta bs_miss+1
    sta bs_full
    sta bs_full+1
    sta bs_sum
    sta bs_sum+1
    ldx #0
spot:
    ldy sock_build,x
    lda sock_item,x
    cmp #$FF
    bne in
    lda #1
    sta bs_full,y
    lda sock_tier,x
    bne next
    lda #1
    sta bs_miss,y
    bne next
in:
    stx tmp+3
    sty tmp+2
    tay
    lda sock_shape,x
    jsr grade_of
    ldy tmp+2
    clc
    adc bs_sum,y
    sta bs_sum,y
    ldx tmp+3
next:
    inx
    cpx #NUM_SOCKS
    bne spot
    lda bs_miss         ; the first quests
    bne :+
    lda quests
    ora #Q_SHELTER
    sta quests
:   lda bs_miss+1
    bne :+
    lda quests
    ora #Q_CAR
    sta quests
:   lda q_old           ; the better ones, once they are open
    and #Q_FIRST3
    cmp #Q_FIRST3
    bne news
    lda bs_full
    bne :+
    lda bs_sum
    cmp #BETTER_SHELTER
    bcc :+
    lda quests
    ora #Q_BSHELTER
    sta quests
:   lda bs_full+1
    bne news
    lda bs_sum+1
    cmp #BETTER_CAR
    bcc news
    lda quests
    ora #Q_BCAR
    sta quests
news:
    lda q_old           ; just done
    eor #$FF
    and quests
    bne :+
    rts
:   ldx state
    cpx #ST_PLAY
    beq quest_news
    ora q_late          ; in a menu: later
    sta q_late
    jmp reveal
.endproc

; tell about the quests A that are just done (and open the better ones)
.proc quest_news
    ldx #0
:   lsr a
    bcs :+
    inx
    bne :-
:   stx tmp+2
    jsr msg_clear
    jsr stri
    .byte "QUEST DONE: ", 0
    ldx tmp+2
    lda quest_lo,x
    sta ptr
    lda quest_hi,x
    sta ptr+1
    jsr msg_str
    jsr msg_show
    lda #SFX_MEMORY
    jsr sfx
    lda q_old           ; all three first ones now: the better ones open
    and #Q_FIRST3
    cmp #Q_FIRST3
    beq done
    lda quests
    and #Q_FIRST3
    cmp #Q_FIRST3
    bne done
    jsr sayi
    .byte "NEW QUESTS: BUILD BETTER ONES!", 0
    jmp reveal
done:
    rts
.endproc

; once the first 3 quests are done, the better build spots are on the camp
.proc reveal
    lda quests
    and #Q_FIRST3
    cmp #Q_FIRST3
    bne done
    lda scr
    cmp #BUILD_SCR
    bne done
    ldx #0
loop:
    lda sock_tier,x
    beq next
    ldy sock_cell,x
    lda map,y
    bmi next            ; there already
    stx rv_i
    txa
    ora #$80
    ldx state
    cpx #ST_PLAY
    bne quiet
    pha
    tya
    tax
    pla
    jsr set_cell
    jmp :+
quiet:
    sta map,y           ; in a menu: the screen is drawn on the way back
:   ldx rv_i
next:
    inx
    cpx #NUM_SOCKS
    bne loop
done:
    rts
.endproc

quest_lo: .lobytes str_q0, str_q1, str_q2, str_q3, str_q4, str_q5
quest_hi: .hibytes str_q0, str_q1, str_q2, str_q3, str_q4, str_q5
str_q0: .byte "A SHELTER", 0
str_q1: .byte "A WEAPON", 0
str_q2: .byte "A CAR", 0
str_q3: .byte "BETTER SHELTER", 0
str_q4: .byte "BETTER WEAPON", 0
str_q5: .byte "BETTER CAR", 0

; the better car takes you (both) to the far end of the dump
.proc drive_far
    lda #FAR_SCR
    jsr rom_map         ; arrive under the parked car
    ldy #0
:   lda (ptr),y
    cmp #T_CARPARK
    beq :+
    iny
    cpy #MAP_W * MAP_H
    bne :-
    ldy #0
:   tya
    asl a
    asl a
    asl a
    asl a
    sta px
    tya
    and #$F0
    clc
    adc #MAP_TOP + 16 - 4
    sta py
    lda #FAR_SCR
    jmp drive_to
.endproc

; the parked car takes you back to the camp
.proc drive_home
    lda #START_X
    sta px
    lda #START_Y
    sta py
    lda #BUILD_SCR
.endproc
; (falls through)
.proc drive_to
    sta scr
    lda #DIR_DOWN
    sta pdir
    lda #0
    sta swing_t
    sta hb_x1
    jsr place_other
    lda #0
    sta p2_save + (swing_t - px)
    sta p2_save + (hb_x1 - px)
    jsr hud_row1
    jsr hud_row3
    jsr enter_world
    lda #1
    sta moved
    jsr sayi
    .byte "VROOM! THE JUNK CAR RUNS!", 0
    sec
    rts
.endproc
