; The junk shop at the camp (A at the counter). Today's customer is an
; alien in some mood: it pays an item's coins plus up to MOOD_PERCENT %
; more. Jewellery and inventions pay best. You can buy chicken here.
;
;   rows 7-14  what you carry and what the customer offers
;   row 16     a bucket of chicken     row 17   leave

SHOP_ROW = 7

.segment "CODE"

.proc enter_shop
    jsr random
    and #$1F
:   cmp #MOOD_MAX16 + 1
    bcc :+
    sbc #MOOD_MAX16 + 1
    jmp :-
:   sta mood
    jsr random
    and #$0F
:   cmp #NUM_CUST
    bcc :+
    sbc #NUM_CUST
    jmp :-
:   sta cust
    lda #0
    sta cur
    jsr msg_clear
    jsr stri
    .byte "  THE ALIEN LOOKS AT YOUR JUNK.", 0
    jsr draw_shop
    lda #ST_SHOP
    sta state
    lda #SONG_SHOP
    jmp music_play
.endproc

; prices[] = what the customer pays for each thing you carry
.proc make_prices
    ldx #0
loop:
    cpx carry_n
    bcs done
    ldy carry,x
    lda item_value,y
    sta tmp             ; value
    sta tmp+1
    lda #0
    sta tmp+2           ; value * mood, 16 bits in tmp+1 (lo), tmp+2 (hi)
    sta tmp+3
    ldy mood
:   dey
    bmi :+
    lda tmp+3
    clc
    adc tmp
    sta tmp+3
    bcc :-
    inc tmp+2
    jmp :-
:   lda tmp+3           ; / 16
    lsr tmp+2
    ror a
    lsr tmp+2
    ror a
    lsr tmp+2
    ror a
    lsr tmp+2
    ror a
    clc
    adc tmp
    bcc :+
    lda #255
:   sta prices,x
    inx
    bne loop
done:
    rts
.endproc

.proc draw_shop
    jsr make_prices
    jsr ppu_off
    lda #3
    jsr clear_screen
    lda #<str_shop
    sta ptr
    lda #>str_shop
    sta ptr+1
    lda #2
    ldy #8
    jsr print_at
    lda #<str_today
    sta ptr
    lda #>str_today
    sta ptr+1
    lda #4
    ldy #2
    jsr print_at
    ldx cust
    lda cust_lo,x
    sta ptr
    lda cust_hi,x
    sta ptr+1
    lda #4
    ldy #9
    jsr print_at
    lda #<str_have
    sta ptr
    lda #>str_have
    sta ptr+1
    lda #5
    ldy #2
    jsr print_at
    lda coins
    jsr to_dec
    lda #<num_buf
    sta ptr
    lda #>num_buf
    sta ptr+1
    lda #0
    sta num_buf+3       ; (num_buf is followed by a 0 here)
    lda #5
    ldy #13
    jsr print_at
    ldx #0              ; the list
list:
    cpx carry_n
    bcs extras
    stx cur_old
    ldy carry,x
    lda item_name_lo,y
    sta ptr
    lda item_name_hi,y
    sta ptr+1
    txa
    clc
    adc #SHOP_ROW
    sta row
    ldy #4
    jsr print_at
    ldx cur_old
    lda prices,x
    bne price
    lda #<str_no_thanks
    sta ptr
    lda #>str_no_thanks
    sta ptr+1
    lda row
    ldy #18
    jsr print_at
    jmp next
price:
    jsr to_dec
    lda #'$'
    sta price_buf
    lda num_buf
    sta price_buf+1
    lda num_buf+1
    sta price_buf+2
    lda num_buf+2
    sta price_buf+3
    lda #<price_buf
    sta ptr
    lda #>price_buf
    sta ptr+1
    lda row
    ldy #18
    jsr print_at
next:
    ldx cur_old
    inx
    bne list
extras:
    lda #<str_buy
    sta ptr
    lda #>str_buy
    sta ptr+1
    lda #16
    ldy #4
    jsr print_at
    lda #<str_leave
    sta ptr
    lda #>str_leave
    sta ptr+1
    lda #17
    ldy #4
    jsr print_at
    lda #<str_shop_keys
    sta ptr
    lda #>str_shop_keys
    sta ptr+1
    lda #20
    ldy #2
    jsr print_at
    lda #23             ; the message
    jsr msg_row_out
    lda #'>'
    jsr shop_cursor_direct
    jmp ppu_on
.endproc

; the screen row of shop line cur
.proc shop_row
    lda cur
    cmp carry_n
    bcs :+
    adc #SHOP_ROW
    rts
:   sec
    sbc carry_n
    clc
    adc #16
    rts
.endproc

.proc shop_cursor_direct
    pha
    jsr shop_row
    ldy #2
    jsr set_vaddr
    bit PPUSTATUS
    lda vaddr+1
    sta PPUADDR
    lda vaddr
    sta PPUADDR
    pla
    sta PPUDATA
    rts
.endproc

.proc shop_cursor_vb
    pha
    jsr shop_row
    sta tmp+5
    pla
    ldy #2
    jmp vb_char
.endproc

.proc shop_frame
    lda pad_new
    and #PAD_B
    beq :+
    jmp back_to_world
:   lda pad_new
    and #PAD_UP
    beq :+
    lda cur
    beq :+
    lda #' '
    jsr shop_cursor_vb
    dec cur
    lda #'>'
    jsr shop_cursor_vb
    lda #SFX_MENU
    jsr sfx
:   lda pad_new
    and #PAD_DOWN
    beq :+
    lda carry_n
    clc
    adc #1
    cmp cur
    beq :+
    lda #' '
    jsr shop_cursor_vb
    inc cur
    lda #'>'
    jsr shop_cursor_vb
    lda #SFX_MENU
    jsr sfx
:   lda pad_new
    and #PAD_A
    bne :+
    rts
:   lda cur
    cmp carry_n
    bcc sell
    beq buy
    jmp back_to_world
buy:
    lda chicken
    cmp #CHICKEN_MAX
    bcs no_buy
    lda coins
    cmp #CHICKEN_PRICE
    bcc no_buy
    sbc #CHICKEN_PRICE
    sta coins
    inc chicken
    lda #SFX_COIN
    jsr sfx
    jsr msg_clear
    jsr stri
    .byte "  ONE BUCKET OF CHICKEN. ENJOY!", 0
    jmp redraw
no_buy:
    lda #SFX_DENY
    jsr sfx
    jsr msg_clear
    jsr stri
    .byte "  CAN'T BUY: NO COINS OR ROOM.", 0
    jmp redraw
sell:
    tax
    lda prices,x
    bne :+
    lda #SFX_DENY
    jsr sfx
    jsr msg_clear
    jsr stri
    .byte "  THE ALIEN SNIFFS IT. NO.", 0
    jmp redraw
:   sta tmp+2
    lda carry,x
    sta tmp+3
    jsr drop_slot
    lda coins
    clc
    adc tmp+2
    bcc :+
    lda #255
:   sta coins
    lda #SFX_COIN
    jsr sfx
    jsr msg_clear
    jsr stri
    .byte "  SOLD ", 0
    lda tmp+3
    jsr msg_item
    jsr stri
    .byte " FOR $", 0
    lda tmp+2
    jsr msg_num
    lda cur             ; the cursor stays on the list
    beq redraw
    cmp carry_n
    bcc redraw
    dec cur
redraw:
    jsr hud_row1
    jsr hud_row3
    jmp draw_shop
.endproc

str_shop:      .byte "THE JUNK SHOP", 0
str_today:     .byte "TODAY:", 0
str_have:      .byte "YOU HAVE: $", 0
str_no_thanks: .byte "NO THANKS", 0
str_leave:     .byte "LEAVE THE SHOP", 0
str_shop_keys: .byte "A SELL OR BUY    B LEAVE", 0

.segment "BSS"
price_buf: .res 5
.segment "CODE"
