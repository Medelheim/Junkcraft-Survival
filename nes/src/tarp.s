; The tarp: Junkman rolls it out wherever he stands (SELECT) and lays
; junk on it. Recipes ask for shapes, not for things: any junk with the
; right shape fills a slot ("the right shape is enough"). The others wait
; while you build. A weapon is held, not carried, and is drawn from the
; sprites of the junk it is made of.
;
;   rows 6-13  what you carry: [ ] on the tarp or not, the name, the shapes
;   row 16     what it makes (Left/Right when more than one recipe fits)
;   rows 22-   the recipes

LIST_ROW = 6
RESULT_ROW = 16

.segment "BSS"
sel_it:  .res 5         ; the things on the tarp
need_lo: .res 5         ; the shapes a recipe asks for, per slot
need_hi: .res 5
ord:     .res 5         ; the thing in each slot, for the recipe that fits
sel_n:   .res 1
made:    .res 1         ; $FF, or the recipe you just made
tp_r:    .res 1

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
    lda two_p
    beq :+
    lda #<str_player
    sta ptr
    lda #>str_player
    sta ptr+1
    lda #4
    ldy #2
    jsr print_at
    lda cur_p           ; its number
    clc
    adc #'1'
    pha
    lda #4
    ldy #9
    jsr set_vaddr
    bit PPUSTATUS
    lda vaddr+1
    sta PPUADDR
    lda vaddr
    sta PPUADDR
    pla
    sta PPUDATA
:   lda carry_n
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
    ldx made
    jsr msg_recipe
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
    jsr msg_recipe
    lda matches         ; more than one idea?
    sec
    sbc #1
    and matches
    beq :+
    jsr stri
    .byte "  (LEFT/RIGHT)", 0
:   rts
.endproc

; append the name of recipe X
.proc msg_recipe
    lda rec_name_lo,x
    sta ptr
    lda rec_name_hi,x
    sta ptr+1
    jmp msg_str
.endproc

.proc tarp_frame
    lda pad_new
    and #PAD_B
    beq :+
    jmp back_to_world
:   lda pad_new
    and #PAD_SELECT
    beq :+
    jsr eat_chicken     ; a snack while you build
    lda #RESULT_ROW + 1
    jmp msg_row_out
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
    ldx #0              ; the things on the tarp
:   cpx carry_n
    bcs :++
    lda bit_mask,x
    and sel
    beq :+
    ldy sel_n
    cpy #5
    bcs none            ; more than 5 things: no recipe
    lda carry,x
    sta sel_it,y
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
    lda rec_item,x      ; the better weapon waits for the first 3 quests
    cmp #REC_BETTER
    bne :+
    lda quests
    and #Q_FIRST3
    cmp #Q_FIRST3
    bne next
:   jsr load_need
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

; need_lo/hi = the slots of recipe X; X kept
.proc load_need
    lda rec_s0_lo,x
    sta need_lo
    lda rec_s0_hi,x
    sta need_hi
    lda rec_s1_lo,x
    sta need_lo+1
    lda rec_s1_hi,x
    sta need_hi+1
    lda rec_s2_lo,x
    sta need_lo+2
    lda rec_s2_hi,x
    sta need_hi+2
    lda rec_s3_lo,x
    sta need_lo+3
    lda rec_s3_hi,x
    sta need_hi+3
    lda rec_s4_lo,x
    sta need_lo+4
    lda rec_s4_hi,x
    sta need_hi+4
    rts
.endproc

; carry set if the sel_n things fill need[] in some order (ord = that
; order); X kept
.proc try_orders
    stx tmp+7
    ldy sel_n
    lda perm_count,y
    sta tmp+1           ; orders left
    lda perm_start_lo,y
    clc
    adc #<perm_data
    sta ptr2
    lda perm_start_hi,y
    adc #>perm_data
    sta ptr2+1
order:
    ldy #0
slot:
    sty tp_r
    lda (ptr2),y        ; which thing goes into slot Y
    tax
    lda sel_it,x
    sta ord,y
    tax
    lda item_mlo,x
    and need_lo,y
    sta tmp
    lda item_mhi,x
    and need_hi,y
    ora tmp
    beq fail
    ldy tp_r
    iny
    cpy sel_n
    bne slot
    ldx tmp+7           ; every slot filled
    sec
    rts
fail:
    lda ptr2
    clc
    adc #5
    sta ptr2
    bcc :+
    inc ptr2+1
:   dec tmp+1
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
:   ldx match_i         ; which thing went in which slot
    stx made
    jsr load_need
    jsr try_orders
    ldx carry_n         ; take the things off the tarp, last first
:   dex
    bmi :+
    lda bit_mask,x
    and sel
    beq :-
    stx cur_old
    jsr drop_slot
    ldx cur_old
    jmp :-
:   ldx made
    lda rec_item,x
    cmp #REC_BETTER
    beq weapon
    cmp #REC_WEAPON
    beq weapon
    ldx carry_n         ; a thing: into your hands
    sta carry,x
    inc carry_n
    jmp done
weapon:
    jsr make_weapon
done:
    lda #SFX_CRAFT
    jsr sfx
    lda #0
    sta sel
    sta cur
    jsr find_matches
    jsr draw_tarp
    jmp hud_row3
.endproc

; the weapon from the things in ord: the LONG one is the shaft, the
; recipe says which is the head. The old weapon comes apart into your hands
.proc make_weapon
    lda wp_kind
    beq new
    ldy cur_p
    lda wp_shaft
    jsr give_item
    ldy cur_p
    lda wp_head
    jsr give_item
    lda wp_extra
    cmp #$FF
    beq new
    ldy cur_p
    jsr give_item
new:
    ldx made
    lda #1
    ldy rec_item,x
    cpy #REC_BETTER
    bne :+
    lda #2
:   sta wp_kind
    lda ord
    sta wp_shaft
    ldy rec_head,x
    lda ord,y
    sta wp_head
    lda #$FF
    sta wp_extra
    lda wp_kind
    cmp #2
    bne :+
    lda ord+4
    sta wp_extra
:   ldy wp_shaft        ; damage: (shaft + head) / 2, 1-3
    lda #SHI_LONG
    jsr grade_of
    sta tmp+2
    ldy wp_head
    lda #SHI_POINT
    jsr grade_of
    sta tmp+3
    lda #SHI_SHARP
    jsr grade_of
    cmp tmp+3
    bcc :+
    sta tmp+3
:   lda #SHI_ROUND
    jsr grade_of
    cmp tmp+3
    bcc :+
    sta tmp+3
:   lda tmp+2
    clc
    adc tmp+3
    lsr a
    bne :+
    lda #1
:   cmp #4
    bcc :+
    lda #3
:   ldy wp_kind
    cpy #2
    bne :+
    clc
    adc #1
:   sta wp_dmg
    lda #Q_WEAPON
    ldy wp_kind
    cpy #2
    bne :+
    lda #Q_WEAPON + Q_BWEAPON
:   sta q_add
    jmp check_quests
.endproc

str_tarp:       .byte "THE TARP: WHAT CAN YOU MAKE?", 0
str_empty:      .byte "NOTHING TO LAY OUT YET!", 0
str_tarp_keys:  .byte "A PUT ON/OFF   START MAKE IT", 0
str_tarp_keys2: .byte "B ROLL UP  SELECT EAT", 0
str_player:     .byte "PLAYER", 0
str_ideas:      .byte "IDEAS:", 0
