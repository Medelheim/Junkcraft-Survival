; The status bar (tile rows 1-3) and its message line.
;
;   HP *****    FUEL ########   $000
;   (message, or the name of the screen)
;   JUNK 3/8  CHICKEN 2  SICK
;
; Messages are put together in msg_buf (msg_clear, stri, msg_item ...) and
; shown with msg_show; after a while the line goes back to the screen name.

MSG_TIME = 150

.segment "BSS"
line_buf: .res 30
want:     .res 1        ; 2 players: whose row is being built
st_a:     .res 1

.segment "CODE"

.proc msg_clear
    lda #' '
    ldx #29
:   sta msg_buf,x
    dex
    bpl :-
    lda #0
    sta msg_i
    rts
.endproc

; append the string at ptr; returns Y = its length
.proc msg_str
    ldy #0
:   lda (ptr),y
    beq done
    ldx msg_i
    cpx #30
    bcs :+
    sta msg_buf,x
    inc msg_i
:   iny
    bne :--
done:
    rts
.endproc

; append the string that follows the jsr
.proc stri
    pla
    sta ptr
    pla
    sta ptr+1
    inc ptr
    bne :+
    inc ptr+1
:   jsr msg_str
    tya                 ; go on after the 0
    clc
    adc ptr
    sta ptr
    bcc :+
    inc ptr+1
:   lda ptr+1
    pha
    lda ptr
    pha
    rts
.endproc

; show the string that follows the jsr as the message
.proc sayi
    jsr msg_clear
    jsr msg_show
    jmp stri
.endproc

.proc msg_show
    lda #MSG_TIME
    sta msg_t
    lda hud_dirty
    ora #2
    sta hud_dirty
    rts
.endproc

.proc msg_item
    tax
    lda item_name_lo,x
    sta ptr
    lda item_name_hi,x
    sta ptr+1
    jmp msg_str
.endproc

.proc msg_shapes
    tax
    lda item_sh_lo,x
    sta ptr
    lda item_sh_hi,x
    sta ptr+1
    jmp msg_str
.endproc

; append the number A (0-255) without leading zeros
.proc msg_num
    jsr to_dec
    ldy #0
    lda num_buf
    cmp #'0'
    bne all
    iny
    lda num_buf+1
    cmp #'0'
    bne all
    iny
all:
    lda num_buf,y
    ldx msg_i
    cpx #30
    bcs :+
    sta msg_buf,x
    inc msg_i
:   iny
    cpy #3
    bne all
    rts
.endproc

; A (0-255) -> num_buf: 3 digits
.proc to_dec
    ldx #'0'
:   cmp #100
    bcc :+
    sbc #100
    inx
    bne :-
:   stx num_buf
    ldx #'0'
:   cmp #10
    bcc :+
    sbc #10
    inx
    bne :-
:   stx num_buf+1
    ora #'0'
    sta num_buf+2
    rts
.endproc

.segment "BSS"
num_buf: .res 4        ; 3 digits and a 0
.segment "CODE"

; the message line shows the screen's name
.proc screen_msg
    jsr msg_clear
    ldx scr
    lda scr_name_lo,x
    sta ptr
    lda scr_name_hi,x
    sta ptr+1
    jsr msg_str
    lda #0
    sta msg_t
    lda hud_dirty
    ora #2
    sta hud_dirty
    rts
.endproc

; (2 players: rows 1 and 3 belong to player 1 and 2, so both go out)
.proc hud_row1
    lda #1
    ldx two_p
    beq :+
    lda #5
:   ora hud_dirty
    sta hud_dirty
    rts
.endproc

.proc hud_row3
    lda #4
    ldx two_p
    beq :+
    lda #5
:   ora hud_dirty
    sta hud_dirty
    rts
.endproc

; every frame of play: the message timer, the status word, one row out
.proc hud_update
    lda msg_t
    beq :+
    dec msg_t
    bne :+
    jsr screen_msg
:   jsr status_word
    ldx two_p
    beq :+
    sta st_a
    jsr swap_players
    jsr status_word
    pha
    jsr swap_players
    pla
    asl a
    asl a
    asl a
    ora st_a
:   cmp status_old
    beq :+
    sta status_old
    jsr hud_row3
:   lda hud_dirty
    lsr a
    bcc :+
    lda hud_dirty
    and #$FE
    sta hud_dirty
    lda #1
    jmp send_row
:   lsr a
    bcc :+
    lda hud_dirty
    and #$FD
    sta hud_dirty
    lda #2
    jmp send_row
:   lsr a
    bcc :+
    lda hud_dirty
    and #$FB
    sta hud_dirty
    lda #3
    jmp send_row
:   rts
.endproc

; queue status row A (1-3)
.proc send_row
    pha
    jsr build_row
    pla
    ldy #1
    jsr set_vaddr
    lda #30
    jsr vb_open
    ldy #0
:   lda line_buf,y
    sta vbuf,x
    inx
    iny
    cpy #30
    bne :-
    jmp vb_close
.endproc

; all three rows, straight to the PPU (rendering off)
.proc hud_draw_all
    lda #1
:   pha
    jsr build_row
    pla
    pha
    ldy #1
    jsr set_vaddr
    lda vaddr+1
    sta PPUADDR
    lda vaddr
    sta PPUADDR
    ldy #0
:   lda line_buf,y
    sta PPUDATA
    iny
    cpy #30
    bne :-
    pla
    clc
    adc #1
    cmp #4
    bne :--
    lda #0
    sta hud_dirty
    rts
.endproc

; line_buf = status row A
.proc build_row
    pha
    lda #' '
    ldx #29
:   sta line_buf,x
    dex
    bpl :-
    pla
    cmp #2
    beq row2
    ldx two_p
    beq :+
    jmp duo_row
:   cmp #2
    bcs row3
    lda #'H'            ; HP and hearts
    sta line_buf
    lda #'P'
    sta line_buf+1
    ldx #0
:   lda #'*'
    cpx hp
    bcc :+
    lda #'.'
:   sta line_buf+3,x
    inx
    cpx #HP_MAX
    bne :--
    ldx #3              ; FUEL and its blocks
:   lda str_fuel,x
    sta line_buf+12,x
    dex
    bpl :-
    ldx #0
    lda #0
    sta tmp
:   lda #'#'
    ldy fuel
    cpy tmp
    beq :+
    bcs :++
:   lda #'_'
:   sta line_buf+17,x
    lda tmp
    clc
    adc #FUEL_BLOCK
    sta tmp
    inx
    cpx #8
    bne :---
    lda #'$'
    sta line_buf+26
    lda coins
    jsr to_dec
    ldx #2
:   lda num_buf,x
    sta line_buf+27,x
    dex
    bpl :-
    rts
row2:
    ldx #29
:   lda msg_buf,x
    sta line_buf,x
    dex
    bpl :-
    rts
row3:
    ldx #4
:   lda str_junk,x
    sta line_buf,x
    dex
    bpl :-
    lda carry_n
    ora #'0'
    sta line_buf+5
    lda #'/'
    sta line_buf+6
    lda #CARRY_MAX
    ora #'0'
    sta line_buf+7
    ldx #7
:   lda str_chicken,x
    sta line_buf+10,x
    dex
    bpl :-
    lda chicken
    ora #'0'
    sta line_buf+18
    jsr status_word
    asl a
    asl a
    asl a
    tay
    ldx #0
:   lda status_words,y
    sta line_buf+21,x
    iny
    inx
    cpx #8
    bne :-
    rts
.endproc
; 2 players: row 1 or 3 (A) is one player's (junk, coins and chicken
; are shared)
;   1 *****  ######## SICK  J3 $000
;   2 *****  ######## POWER J5 C2
.proc duo_row
    ldx #0
    cmp #3
    bne :+
    inx
:   stx want
    cpx cur_p
    beq duo_fill
    jsr swap_players
    jsr duo_fill
    jmp swap_players
.endproc

.proc duo_fill
    lda want
    clc
    adc #'1'
    sta line_buf
    ldx #0
:   lda #'*'
    cpx hp
    bcc :+
    lda #'.'
:   sta line_buf+2,x
    inx
    cpx #HP_MAX
    bne :--
    ldx #0
    lda #0
    sta tmp
:   lda #'#'
    ldy fuel
    cpy tmp
    beq :+
    bcs :++
:   lda #'_'
:   sta line_buf+9,x
    lda tmp
    clc
    adc #FUEL_BLOCK
    sta tmp
    inx
    cpx #8
    bne :---
    jsr status_word
    sta tmp
    asl a
    asl a
    adc tmp             ; 5 letters each
    tay
    ldx #0
:   lda duo_words,y
    sta line_buf+18,x
    iny
    inx
    cpx #5
    bne :-
    lda #'J'
    sta line_buf+24
    lda carry_n
    ora #'0'
    sta line_buf+25
    lda want
    bne chick
    lda #'$'
    sta line_buf+26
    lda coins
    jsr to_dec
    ldx #2
:   lda num_buf,x
    sta line_buf+27,x
    dex
    bpl :-
    rts
chick:
    lda #'C'
    sta line_buf+27
    lda chicken
    ora #'0'
    sta line_buf+28
    rts
.endproc
duo_words: .byte "     DIZZYSICK POWERTIREDOUT! "

str_fuel:    .byte "FUEL"
str_junk:    .byte "JUNK "
str_chicken: .byte "CHICKEN "
status_words:
    .byte "        "
    .byte "DIZZY!  "
    .byte "SICK    "
    .byte "GREASY  "
    .byte "TIRED   "
    .byte "OUT!    "

; A = what to show at the end of row 3 (0-4, see status_words)
.proc status_word
    lda ko
    beq :+
    lda #5
    rts
:   lda dizzy
    beq :+
    lda #1
    rts
:   lda sick
    beq :+
    lda #2
    rts
:   lda greasy
    beq :+
    lda #3
    rts
:   lda fuel
    bne :+
    lda #4
    rts
:   lda #0
    rts
.endproc
