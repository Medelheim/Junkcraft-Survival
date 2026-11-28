; The tarp: Junkman rolls it out wherever he stands (B) and lays junk on
; it. Recipes ask for shapes, not for things: any junk with the right
; shape fills a slot ("the right shape is enough"). The others wait while
; you build.
;
;   rows 6-13  what you carry: [ ] on the tarp or not, the name, the shapes
;   row 16     what it makes (Left/Right when more than one recipe fits)
;   rows 22-   the recipes

LIST_ROW = 6
RESULT_ROW = 16

.segment "BSS"
sel_sh:  .res 4         ; the shapes of the things on the tarp
need:    .res 4         ; the shapes a recipe asks for
sel_n:   .res 1
made:    .res 1         ; $FF, or what you just made

.segment "CODE"

.proc enter_tarp
    lda #0
    sta sel
    sta cur
    lda #$FF
    sta made
    jsr find_matches
    jsr draw_tarp
    lda #ST_TARP
    sta state
    rts
.endproc

.proc draw_tarp
    jsr ppu_off
    lda #0
    jsr clear_screen
    lda #<str_tarp
    sta ptr
    lda #>str_tarp
    sta ptr+1
    lda #2
    ldy #2
    jsr print_at
    lda carry_n
    bne list
    lda #<str_empty
    sta ptr
    lda #>str_empty
    sta ptr+1
    lda #LIST_ROW
    ldy #4
    jsr print_at
    jmp recipes
list:
    ldx #0
:   stx cur_old
    jsr item_line
    ldx cur_old
    inx
    cpx carry_n
    bne :-
    lda #'>'
    ldx cur
    jsr cursor_direct
recipes:
    lda #<str_tarp_keys
    sta ptr
    lda #>str_tarp_keys
    sta ptr+1
    lda #19
    ldy #2
    jsr print_at
    lda #<str_tarp_keys2
    sta ptr
    lda #>str_tarp_keys2
    sta ptr+1
    lda #20
    ldy #2
    jsr print_at
    lda #<str_ideas
    sta ptr
    lda #>str_ideas
    sta ptr+1
    lda #22
    ldy #2
    jsr print_at
    ldx #0
:   stx cur_old
    lda rec_line_lo,x
    sta ptr
    lda rec_line_hi,x
    sta ptr+1
    txa
    clc
    adc #23
    ldy #3
    jsr print_at
    ldx cur_old
    inx
    cpx #NUM_RECIPES
    bne :-
    jsr result_line
    lda #RESULT_ROW
    jsr msg_row_out
    lda made
    cmp #$FF
    beq :+
    jsr msg_clear       ; what you just made
    jsr stri
    .byte "YOU MADE: ", 0
    lda made
    jsr msg_item
    jsr stri
    .byte "!", 0
    lda #RESULT_ROW + 1
    jsr msg_row_out
:   jsr ppu_on
    rts
.endproc

; print carry slot X's line (rendering off): box, name, shapes
.proc item_line
    txa
    clc
    adc #LIST_ROW
    sta row
    jsr box_char
    pha
    lda row
    ldy #4
    jsr set_vaddr
    bit PPUSTATUS
    lda vaddr+1
    sta PPUADDR
    lda vaddr
    sta PPUADDR
    pla
    sta PPUDATA
    ldy carry,x
    lda item_name_lo,y
    sta ptr
    lda item_name_hi,y
    sta ptr+1
    lda row
    ldy #6
    jsr print_at
    ldx cur_old
    ldy carry,x
    lda item_sh_lo,y
    sta ptr
    lda item_sh_hi,y
    sta ptr+1
    lda row
    ldy #18
    jmp print_at
.endproc

; A = '[' or ']' (on the tarp) for slot X; X kept
.proc box_char
    lda bit_mask,x
    and sel
    beq :+
    lda #']'
    rts
:   lda #'['
    rts
.endproc

; the cursor A at slot X, rendering off
.proc cursor_direct
    pha
    txa
    clc
    adc #LIST_ROW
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

; msg_buf out at row A, column 1: straight when rendering is off, else queued
.proc msg_row_out
    ldx ppu_busy
    beq queue
    ldy #1
    jsr set_vaddr
    bit PPUSTATUS
    lda vaddr+1
    sta PPUADDR
    lda vaddr
    sta PPUADDR
    ldx #0
:   lda msg_buf,x
    sta PPUDATA
    inx
    cpx #30
    bne :-
    rts
queue:
    ldy #1
    jsr set_vaddr
    lda #30
    jsr vb_open
    ldy #0
:   lda msg_buf,y
    sta vbuf,x
    inx
    iny
    cpy #30
    bne :-
    jmp vb_close
.endproc

; msg_buf = what the tarp makes
.proc result_line
    jsr msg_clear
    jsr stri
    .byte " MAKES: ", 0
    lda matches
    bne :+
    jsr stri
    .byte "NOTHING YET", 0
    rts
:   ldx match_i
    lda rec_item,x
    jsr msg_item
    lda matches         ; more than one idea?
    sec
    sbc #1
    and matches
    beq :+
    jsr stri
    .byte "  (LEFT/RIGHT)", 0
:   rts
.endproc

.proc tarp_frame
    lda pad_new
    and #PAD_B
    beq :+
    jmp back_to_world
:   lda pad_new
    and #PAD_START
    beq :+
    jmp make_it
:   lda carry_n
    bne :+
    rts
:   lda pad_new
    and #PAD_UP
    beq :+
    lda cur
    beq :+
    jsr cursor_off
    dec cur
    jsr cursor_on
:   lda pad_new
    and #PAD_DOWN
    beq :+
    ldx cur
    inx
    cpx carry_n
    bcs :+
    jsr cursor_off
    inc cur
    jsr cursor_on
:   lda pad_new
    and #PAD_A
    beq :+
    ldx cur
    lda bit_mask,x
    eor sel
    sta sel
    lda #SFX_MENU
    jsr sfx
    ldx cur             ; the box
    txa
    clc
    adc #LIST_ROW
    sta tmp+5
    jsr box_char
    ldy #4
    jsr vb_char
    jsr find_matches
    jsr show_result
:   lda pad_new
    and #PAD_RIGHT
    beq :+
    jsr next_match
:   lda pad_new
    and #PAD_LEFT
    beq :+
    jsr prev_match
:   rts
.endproc

.proc cursor_off
    lda #' '
    jmp cursor_vb
.endproc

.proc cursor_on
    lda #SFX_MENU
    jsr sfx
    lda #'>'
.endproc
; (falls through)
.proc cursor_vb
    pha
    lda cur
    clc
    adc #LIST_ROW
    sta tmp+5
    pla
    ldy #2
    jmp vb_char
.endproc

.proc show_result
    jsr result_line
    lda #RESULT_ROW
    jmp msg_row_out
.endproc

.proc next_match
    lda matches
    beq done
    ldx match_i
:   inx
    cpx #8
    bcc :+
    ldx #0
:   lda bit_mask,x
    and matches
    beq :--
    stx match_i
    lda #SFX_MENU
    jsr sfx
    jmp show_result
done:
    rts
.endproc

.proc prev_match
    lda matches
    beq done
    ldx match_i
:   dex
    bpl :+
    ldx #7
:   lda bit_mask,x
    and matches
    beq :--
    stx match_i
    lda #SFX_MENU
    jsr sfx
    jmp show_result
done:
    rts
.endproc

; matches = the recipes that fit what is on the tarp; match_i = the first
.proc find_matches
    lda #0
    sta matches
    sta match_i
    sta sel_n
    ldx #0              ; the shapes on the tarp
:   cpx carry_n
    bcs :++
    lda bit_mask,x
    and sel
    beq :+
    ldy sel_n
    cpy #4
    bcs none            ; more than 4 things: no recipe
    lda carry,x
    tay
    lda item_shape,y
    ldy sel_n
    sta sel_sh,y
    inc sel_n
:   inx
    bne :--
:   lda sel_n
    beq none
    ldx #NUM_RECIPES - 1
recipe:
    lda rec_n,x
    cmp sel_n
    bne next
    lda rec_s0,x
    sta need
    lda rec_s1,x
    sta need+1
    lda rec_s2,x
    sta need+2
    lda rec_s3,x
    sta need+3
    jsr try_orders
    bcc next
    lda bit_mask,x
    ora matches
    sta matches
    stx match_i         ; the lowest recipe that fits
next:
    dex
    bpl recipe
none:
    rts
.endproc

; carry set if the sel_n things fill need[] in some order; X kept
.proc try_orders
    stx tmp+7
    ldy sel_n
    lda perm_count,y
    sta tmp+1           ; orders left
    lda perm_start,y
    sta tmp             ; index into perm_data
order:
    ldx #0
slot:
    txa
    clc
    adc tmp
    tay
    lda perm_data,y     ; which thing goes into slot X
    tay
    lda sel_sh,y
    and need,x
    beq fail
    inx
    cpx sel_n
    bne slot
    ldx tmp+7           ; every slot filled
    sec
    rts
fail:
    lda tmp
    clc
    adc #4
    sta tmp
    dec tmp+1
    bne order
    ldx tmp+7
    clc
    rts
.endproc

; build what the tarp shows: the things go, the new thing is yours
.proc make_it
    lda matches
    bne :+
    lda #SFX_DENY
    jmp sfx
:   ldx carry_n         ; take the things off the tarp, last first
:   dex
    bmi :+
    lda bit_mask,x
    and sel
    beq :-
    stx cur_old
    jsr drop_slot
    ldx cur_old
    jmp :-
:   ldx match_i
    lda rec_item,x
    sta made
    ldx carry_n
    sta carry,x
    inc carry_n
    lda #SFX_CRAFT
    jsr sfx
    lda #0
    sta sel
    sta cur
    jsr find_matches
    jsr draw_tarp
    jmp hud_row3
.endproc

str_tarp:       .byte "THE TARP: WHAT CAN YOU MAKE?", 0
str_empty:      .byte "NOTHING TO LAY OUT YET!", 0
str_tarp_keys:  .byte "A PUT ON/OFF   START MAKE IT", 0
str_tarp_keys2: .byte "B ROLL UP THE TARP", 0
str_ideas:      .byte "IDEAS:", 0
