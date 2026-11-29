; The finished car, driven, and the shelter's door.
;
; A on a spot of the finished car (or next to it where it is parked) gets
; you in. You are the car then: 32 x 32, drawn from its own parts (the
; wheels in the corners of its build grid, the body in the middle). The
; other player rides along. It is fast, slime can't hurt you in it, and it
; knocks the others over. A gets out: next to its build spots at the camp
; it goes back on them (to work on it), anywhere else it stays parked.
; Only the better car drives over rubble (&): the way to THE FAR END.
;
; px, py is the top left of the car while driving. It collides with
; x+2 to x+29, y+6 to y+30.

CAR_L = 2
CAR_M = 16
CAR_R = 29
CAR_T = 6
CAR_C = 18
CAR_B = 30

.segment "BSS"
cx_t:   .res 1
cy_t:   .res 1
car_i:  .res 1
rough:  .res 1          ; 1 = blocked by rubble this frame

.segment "CODE"

; the driver's frame
.proc car_turn
    lda pad_new
    and #PAD_A
    beq :+
    jmp get_out
:   lda #0
    sta rough
    jsr car_move
    lda moved
    bne done
    lda rough           ; rubble: a hint (once in a while)
    beq :+
    lda msg_t
    bne :+
    jsr sayi
    .byte "TOO ROUGH. THE BETTER CAR CAN.", 0
:   jsr timers
    lda #0
    sta swing_t
    sta hb_x1
    lda two_p           ; the other one rides along
    beq done
    lda px
    sta p2_save
    lda py
    sta p2_save + (py - px)
done:
    rts
.endproc

.proc car_move
    lda #0
    sta step_dx
    sta step_dy
    lda pad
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
    bne :+
    sta pmoving
    rts
:   lda #1
    sta pmoving
    inc panim
    lda #CAR_SPEED
    ldx quests
    cpx #Q_BCAR         ; (the better car is the highest quest bit)
    bcc :+
    lda #CAR_SPEED_BETTER
:   clc
    adc pacc
    sta pacc
    lsr a
    lsr a
    lsr a
    lsr a
    sta car_i           ; whole pixels this frame
    lda pacc
    and #$0F
    sta pacc
    lda car_i
    beq done
steps:
    jsr car_step_x
    lda moved
    bne done
    jsr car_step_y
    lda moved
    bne done
    dec car_i
    bne steps
done:
    rts
.endproc

.proc car_step_x
    lda step_dx
    bne :+
    rts
:   bmi left
    lda px
    cmp #224
    bcc :+
    jmp car_exit_e
:   clc
    adc #CAR_R + 1
    jmp try
left:
    lda px
    bne :+
    jmp car_exit_w
:   clc
    adc #CAR_L - 1
try:
    sta cx_t
    lda py
    clc
    adc #CAR_T
    sta cy_t
    jsr car_solid
    bcs blocked
    lda py
    clc
    adc #CAR_C
    sta cy_t
    jsr car_solid
    bcs blocked
    lda py
    clc
    adc #CAR_B
    sta cy_t
    jsr car_solid
    bcs blocked
    lda px
    clc
    adc step_dx
    sta px
blocked:
    rts
.endproc

.proc car_step_y
    lda step_dy
    bne :+
    rts
:   bmi up
    lda py
    clc
    adc #CAR_B + 1
    cmp #MAP_TOP + MAP_H * 16
    bcc try
    jmp car_exit_s
up:
    lda py
    clc
    adc #CAR_T - 1
    cmp #MAP_TOP
    bcs try
    jmp car_exit_n
try:
    sta cy_t
    lda px
    clc
    adc #CAR_L
    sta cx_t
    jsr car_solid
    bcs blocked
    lda px
    clc
    adc #CAR_M
    sta cx_t
    jsr car_solid
    bcs blocked
    lda px
    clc
    adc #CAR_R
    sta cx_t
    jsr car_solid
    bcs blocked
    lda py
    clc
    adc step_dy
    sta py
blocked:
    rts
.endproc

; carry set if the car can't drive on pixel cx_t, cy_t
.proc car_solid
    ldx cx_t
    ldy cy_t
    jsr cell_at
    jsr cell_flags
.endproc
; (falls through)
; A = terrain flags: carry set if the car can't drive there
.proc car_blocked
    tax
    and #F_SOLID
    beq ok
    txa
    and #F_ROUGH
    beq no
    lda quests          ; rubble: the better car only
    and #Q_BCAR
    bne ok
    lda #1
    sta rough
no:
    sec
    rts
ok:
    clc
    rts
.endproc

; ---------------------------------------------------------------- the edges

.proc car_exit_e
    ldx scr
    lda scr_e,x
    ldx #0
    ldy py
    jmp car_exit
.endproc

.proc car_exit_w
    ldx scr
    lda scr_w,x
    ldx #224
    ldy py
    jmp car_exit
.endproc

.proc car_exit_n
    ldx scr
    lda scr_n,x
    ldx px
    ldy #MAP_TOP + MAP_H * 16 - CAR_B - 2
    jmp car_exit
.endproc

.proc car_exit_s
    ldx scr
    lda scr_s,x
    ldx px
    ldy #MAP_TOP - CAR_T
.endproc
; (falls through)
; drive into screen A at X, Y if the car fits there
.proc car_exit
    cmp #$FF
    beq no
    sta ex_scr
    stx ex_x
    sty ex_y
    ldy #8              ; the 9 points of the car
loop:
    sty car_i
    lda ex_x
    clc
    adc car_px,y
    tax
    lda ex_y
    clc
    adc car_py,y
    tay
    lda ex_scr
    jsr rom_flags
    jsr car_blocked
    bcs no
    ldy car_i
    dey
    bpl loop
    lda ex_scr
    jmp exit_to::go
no:
    rts
.endproc
car_px: .byte CAR_L, CAR_M, CAR_R, CAR_L, CAR_M, CAR_R, CAR_L, CAR_M, CAR_R
car_py: .byte CAR_T, CAR_T, CAR_T, CAR_C, CAR_C, CAR_C, CAR_B, CAR_B, CAR_B

; ---------------------------------------------------------------- in and out

; carry set if the parked car is next to you (not the one on its spots)
.proc car_near
    lda car_away
    beq no
    lda driving
    bne no
    lda car_scr
    cmp scr
    bne no
    lda car_x
    clc
    adc #8
    sec
    sbc px
    bcs :+
    eor #$FF
    adc #1
:   cmp #22
    bcs no
    lda car_y
    clc
    adc #8
    sec
    sbc py
    bcs :+
    eor #$FF
    adc #1
:   cmp #22
    bcs no
    sec
    rts
no:
    clc
    rts
.endproc

; get in the car (from its spots, or where it is parked); carry set
.proc get_in
    lda car_away
    bne parked
    lda #CAR_HOME_X     ; off its spots
    sta car_x
    lda #CAR_HOME_Y
    sta car_y
    lda #1
    sta car_away
    jsr car_redraw
parked:
    lda #1
    sta driving
    lda cur_p
    sta drv_p
    lda car_x
    sta px
    lda car_y
    sta py
    lda #0
    sta swing_t
    sta hb_x1
    sta pacc
    lda two_p
    beq :+
    lda px
    sta p2_save
    lda py
    sta p2_save + (py - px)
    lda #0
    sta p2_save + (swing_t - px)
    sta p2_save + (hb_x1 - px)
:   lda #SFX_CRAFT
    jsr sfx
    jsr sayi
    .byte "VROOM! A GETS OUT.", 0
    sec
    rts
.endproc

; out of the car: back on its spots if it is next to them, else parked
.proc get_out
    lda #0
    sta driving
    lda scr
    cmp #BUILD_SCR
    bne park
    lda px
    sec
    sbc #CAR_HOME_X
    bcs :+
    eor #$FF
    adc #1
:   cmp #16
    bcs park
    lda py
    sec
    sbc #CAR_HOME_Y
    bcs :+
    eor #$FF
    adc #1
:   cmp #16
    bcs park
    lda #0              ; home
    sta car_away
    jsr car_redraw
    jsr out
    jsr sayi
    .byte "BACK ON ITS SPOTS. WORK ON IT!", 0
    rts
park:
    lda scr
    sta car_scr
    lda px
    sta car_x
    lda py
    sta car_y
    jsr out
    jsr sayi
    .byte "PARKED. A NEXT TO IT GETS IN.", 0
    rts
out:
    lda px              ; you stand where its middle was
    clc
    adc #8
    sta px
    lda py
    clc
    adc #6
    sta py
    lda #DIR_DOWN
    sta pdir
    lda #SFX_MENU
    jsr sfx
    jmp place_other
.endproc

; redraw the car's spots (it left them or came back)
.proc car_redraw
    ldx #0
loop:
    stx car_i
    lda sock_build,x
    beq next
    lda scr
    cmp #BUILD_SCR
    bne next
    ldy sock_cell,x
    lda map,y
    bpl next            ; not shown yet (a better spot)
    pha
    tya
    tax
    pla
    jsr set_cell
next:
    ldx car_i
    inx
    cpx #NUM_SOCKS
    bne loop
    rts
.endproc

; ---------------------------------------------------------------- the door

; walked into the shelter's door: in (from the camp) or out
.proc door_check
    lda px
    clc
    adc #8
    tax
    lda py
    clc
    adc #12
    tay
    jsr cell_at
    bcs no
    jsr cell_flags
    and #F_DOOR
    beq no
    lda #DIR_DOWN
    sta pdir
    lda scr
    cmp #SHELTER_SCR
    beq leave
    lda #DIR_UP
    sta pdir
    lda #SHELTER_IN_X
    sta ex_x
    lda #SHELTER_IN_Y
    sta ex_y
    lda #SHELTER_SCR
    jmp exit_to::go
leave:
    lda #CAMP_DOOR_X
    sta ex_x
    lda #CAMP_DOOR_Y
    sta ex_y
    lda #BUILD_SCR
    jmp exit_to::go
no:
    rts
.endproc

; ---------------------------------------------------------------- drawing

; the car at tmp, tmp+1 from its parts: the driver (player A's sprite
; palette in tmp+3, $FF = none) peeks out over the body, the wheels at
; the corners
.proc draw_car
    lda tmp
    sta cx_t
    lda tmp+1
    sta cy_t
    lda #0
    sta tmp+3
    ldx #CAR_BODY       ; the body in the middle
    lda #8
    ldy #8
    jsr car_part
    ldx #CAR_WHEEL0
    lda #0
    ldy #0
    jsr car_part
    ldx #CAR_WHEEL1
    lda #16
    ldy #0
    jsr car_part
    ldx #CAR_WHEEL2
    lda #0
    ldy #16
    jsr car_part
    ldx #CAR_WHEEL3
    lda #16
    ldy #16
    jsr car_part
    lda cx_t
    sta tmp
    lda cy_t
    sta tmp+1
    rts
.endproc

; the piece in spot X at cx_t + A, cy_t + Y (nothing if it is empty)
.proc car_part
    clc
    adc cx_t
    bcs no              ; off the right edge
    sta tmp
    tya
    clc
    adc cy_t
    sta tmp+1
    lda sock_item,x
    cmp #$FF
    beq no
    ldy #0
    lda #0
    sta tmp+3
    lda sock_item,x
    jmp draw_item
no:
    rts
.endproc
